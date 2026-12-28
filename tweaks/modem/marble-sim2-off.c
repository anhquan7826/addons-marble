// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Halhadus <eneshakans45@proton.me>
#include <gio/gunixsocketaddress.h>
#include <glib-unix.h>
#include <libqmi-glib.h>
#include <libqrtr-glib.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>

struct policy {
	GMainLoop *loop;
	QrtrBus *bus;
	QrtrNode *node;
	QmiDevice *device;
	QmiClientUim *uim;
	gboolean connecting, busy, pending, ready;
	int result;
};

static void query_status(struct policy *p);

static void fail(struct policy *p, const char *operation, const GError *error)
{
	g_printerr("%s: %s\n", operation, error ? error->message : "failed");
	p->result = EXIT_FAILURE;
	g_main_loop_quit(p->loop);
}

static void ready(struct policy *p)
{
	const char *path = g_getenv("NOTIFY_SOCKET");
	g_autoptr(GError) error = NULL;
	g_autoptr(GSocket) socket = NULL;
	g_autoptr(GSocketAddress) address = NULL;

	if (p->ready)
		return;
	if (path && *path) {
		socket = g_socket_new(G_SOCKET_FAMILY_UNIX, G_SOCKET_TYPE_DATAGRAM, 0, &error);
		if (!socket) {
			fail(p, "Create readiness socket", error);
			return;
		}
		if (*path == '@')
			address = g_unix_socket_address_new_with_type(path + 1, -1, G_UNIX_SOCKET_ADDRESS_ABSTRACT);
		else
			address = g_unix_socket_address_new(path);
		if (g_socket_send_to(socket, address, "READY=1", 7, NULL, &error) != 7) {
			fail(p, "Send readiness notification", error);
			return;
		}
	}
	p->ready = TRUE;
	g_message("SIM slot 2 power policy active");
}

static void request_done(struct policy *p)
{
	p->busy = FALSE;
	if (p->pending) {
		p->pending = FALSE;
		query_status(p);
	}
}

static void power_off_done(QmiClientUim *client, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;
	g_autoptr(QmiMessageUimPowerOffSimOutput) output = qmi_client_uim_power_off_sim_finish(client, res, &error);

	if (!output || !qmi_message_uim_power_off_sim_output_get_result(output, &error)) {
		fail(p, "Power off SIM slot 2", error);
		return;
	}
	g_message("SIM slot 2 powered off");
	ready(p);
	request_done(p);
}

static void status_done(QmiClientUim *client, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;
	g_autoptr(QmiMessageUimGetCardStatusOutput) output = qmi_client_uim_get_card_status_finish(client, res, &error);
	g_autoptr(QmiMessageUimPowerOffSimInput) input = NULL;
	GArray *cards = NULL;
	QmiMessageUimGetCardStatusOutputCardStatusCardsElement *slot;

	if (!output || !qmi_message_uim_get_card_status_output_get_result(output, &error) ||
	    !qmi_message_uim_get_card_status_output_get_card_status(output, NULL, NULL, NULL, NULL, &cards, &error)) {
		fail(p, "Read UIM card status", error);
		return;
	}
	if (!cards || cards->len < 2) {
		fail(p, "UIM did not report physical slot 2", NULL);
		return;
	}
	slot = &g_array_index(cards, QmiMessageUimGetCardStatusOutputCardStatusCardsElement, 1);
	if (slot->card_state == QMI_UIM_CARD_STATE_ABSENT ||
	    (slot->card_state == QMI_UIM_CARD_STATE_ERROR && slot->error_code == QMI_UIM_CARD_ERROR_POWER_DOWN)) {
		ready(p);
		request_done(p);
		return;
	}
	input = qmi_message_uim_power_off_sim_input_new();
	if (!qmi_message_uim_power_off_sim_input_set_slot(input, 2, &error)) {
		fail(p, "Set physical SIM slot", error);
		return;
	}
	qmi_client_uim_power_off_sim(client, input, 10, NULL, (GAsyncReadyCallback)power_off_done, p);
}

static void query_status(struct policy *p)
{
	if (!p->uim)
		return;
	if (p->busy) {
		p->pending = TRUE;
		return;
	}
	p->busy = TRUE;
	qmi_client_uim_get_card_status(p->uim, NULL, 10, NULL, (GAsyncReadyCallback)status_done, p);
}

static void card_status(QmiClientUim *client, QmiIndicationUimCardStatusOutput *output, gpointer data)
{
	(void)client;
	(void)output;
	query_status(data);
}

static void registered(QmiClientUim *client, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;
	QmiUimEventRegistrationFlag mask;
	g_autoptr(QmiMessageUimRegisterEventsOutput) output = qmi_client_uim_register_events_finish(client, res, &error);

	if (!output || !qmi_message_uim_register_events_output_get_result(output, &error) ||
	    !qmi_message_uim_register_events_output_get_event_registration_mask(output, &mask, &error)) {
		fail(p, "Register UIM card indications", error);
		return;
	}
	if (!(mask & QMI_UIM_EVENT_REGISTRATION_FLAG_CARD_STATUS)) {
		fail(p, "UIM rejected card-status indications", NULL);
		return;
	}
	query_status(p);
}

static void allocated(QmiDevice *device, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;
	g_autoptr(QmiMessageUimRegisterEventsInput) input = NULL;
	QmiClient *client = qmi_device_allocate_client_finish(device, res, &error);

	if (!client) {
		fail(p, "Allocate UIM client", error);
		return;
	}
	p->uim = QMI_CLIENT_UIM(client);
	g_signal_connect(p->uim, "card-status", G_CALLBACK(card_status), p);
	input = qmi_message_uim_register_events_input_new();
	if (!qmi_message_uim_register_events_input_set_event_registration_mask(input, QMI_UIM_EVENT_REGISTRATION_FLAG_CARD_STATUS, &error)) {
		fail(p, "Set UIM indication mask", error);
		return;
	}
	qmi_client_uim_register_events(p->uim, input, 10, NULL, (GAsyncReadyCallback)registered, p);
}

static void opened(QmiDevice *device, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;

	if (!qmi_device_open_finish(device, res, &error)) {
		fail(p, "Open QRTR QMI device", error);
		return;
	}
	qmi_device_allocate_client(device, QMI_SERVICE_UIM, QMI_CID_NONE, 10, NULL, (GAsyncReadyCallback)allocated, p);
}

static void device_created(GObject *source, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;

	(void)source;
	p->device = qmi_device_new_from_node_finish(res, &error);
	if (!p->device) {
		fail(p, "Create QRTR QMI device", error);
		return;
	}
	qmi_device_open(p->device, QMI_DEVICE_OPEN_FLAGS_NONE, 10, NULL, (GAsyncReadyCallback)opened, p);
}

static void service_added(QrtrNode *node, guint service, gpointer data)
{
	struct policy *p = data;

	if (service != QMI_SERVICE_UIM || p->connecting)
		return;
	p->connecting = TRUE;
	qmi_device_new_from_node(node, NULL, device_created, p);
}

static void service_removed(QrtrNode *node, guint service, gpointer data)
{
	(void)node;
	if (service == QMI_SERVICE_UIM)
		fail(data, "UIM service disappeared; reconnect required", NULL);
}

static void node_added(QrtrBus *bus, guint id, gpointer data)
{
	struct policy *p = data;

	if (id != 0 || p->node)
		return;
	p->node = qrtr_bus_get_node(bus, id);
	if (!p->node)
		return;
	g_signal_connect(p->node, QRTR_NODE_SIGNAL_SERVICE_ADDED, G_CALLBACK(service_added), p);
	g_signal_connect(p->node, QRTR_NODE_SIGNAL_SERVICE_REMOVED, G_CALLBACK(service_removed), p);
	if (qrtr_node_lookup_port(p->node, QMI_SERVICE_UIM) >= 0)
		service_added(p->node, QMI_SERVICE_UIM, p);
}

static void node_removed(QrtrBus *bus, guint id, gpointer data)
{
	(void)bus;
	if (id == 0)
		fail(data, "Modem QRTR node disappeared; reconnect required", NULL);
}

static void bus_created(GObject *source, GAsyncResult *res, gpointer data)
{
	struct policy *p = data;
	g_autoptr(GError) error = NULL;

	(void)source;
	p->bus = qrtr_bus_new_finish(res, &error);
	if (!p->bus) {
		fail(p, "Create QRTR bus", error);
		return;
	}
	g_signal_connect(p->bus, QRTR_BUS_SIGNAL_NODE_ADDED, G_CALLBACK(node_added), p);
	g_signal_connect(p->bus, QRTR_BUS_SIGNAL_NODE_REMOVED, G_CALLBACK(node_removed), p);
	node_added(p->bus, 0, p);
}

static gboolean startup_timeout(gpointer data)
{
	struct policy *p = data;
	if (!p->ready)
		fail(p, "Timed out waiting for the SIM power policy", NULL);
	return G_SOURCE_REMOVE;
}

static gboolean stop(gpointer data)
{
	struct policy *p = data;
	g_main_loop_quit(p->loop);
	return G_SOURCE_REMOVE;
}

int main(void)
{
	g_autofree char *compatible = NULL;
	gsize len;
	struct policy p = { .result = EXIT_SUCCESS };
	gboolean marble = FALSE;

	if (!g_file_get_contents("/proc/device-tree/compatible", &compatible, &len, NULL))
		return EXIT_FAILURE;
	for (gsize offset = 0; offset < len; offset += strlen(compatible + offset) + 1)
		if (!strcmp(compatible + offset, "xiaomi,marble"))
			marble = TRUE;
	if (!marble) {
		g_printerr("This policy is only for Xiaomi Marble\n");
		return EXIT_FAILURE;
	}
	p.loop = g_main_loop_new(NULL, FALSE);
	g_unix_signal_add(SIGTERM, stop, &p);
	g_unix_signal_add(SIGINT, stop, &p);
	g_timeout_add_seconds(75, startup_timeout, &p);
	qrtr_bus_new(1000, NULL, bus_created, &p);
	g_main_loop_run(p.loop);
	/* Exit closes the QRTR socket; no global UIM reset or SIM power-on. */
	return p.result;
}
