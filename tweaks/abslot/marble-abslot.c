// SPDX-License-Identifier: MIT
/*
 * marble-abslot: show and switch the A/B slot that the Qualcomm Android
 * bootloader (ABL) boots, from Linux.
 *
 * This performs the same steps as ABL's "fastboot set_active" (SetActiveSlot()
 * in QcomModulePkg PartitionTableUpdate.c) and U-Boot's "abslot" command:
 *  - boot_<new>: highest priority, active, full retry count, not unbootable,
 *    successful flag cleared; boot_<old>: lower priority, not active
 *  - when the slot changes: swap the partition type GUIDs of every _a/_b pair,
 *    set the active flag on every partition of the new slot only and switch
 *    the UFS boot LU (which XBL copy runs)
 * The slot attributes live in bits 48-63 of the GPT entries of boot_a/boot_b.
 * Every UFS LUN is a separate disk with its own GPT; both copies of each
 * modified GPT are rewritten and read back. The boot LU is written through
 * the UFS BSG node (CONFIG_SCSI_UFS_BSG).
 */
#include <endian.h>
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <limits.h>
#include <linux/bsg.h>
#include <linux/fs.h>
#include <scsi/scsi_bsg_ufs.h>
#include <scsi/sg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define ATT_PRIORITY_BIT	48
#define ATT_PRIORITY		(3ULL << ATT_PRIORITY_BIT)
#define ATT_ACTIVE		(1ULL << 50)
#define ATT_RETRY_BIT		51
#define ATT_RETRY		(7ULL << ATT_RETRY_BIT)
#define ATT_SUCCESSFUL		(1ULL << 54)
#define ATT_UNBOOTABLE		(1ULL << 55)
#define MAX_PRIORITY		3

#define GPT_SIGNATURE		0x5452415020494645ULL	/* "EFI PART" */
#define NAME_LEN		36
#define MAX_DISKS		16

/* From the kernel's include/ufs/ufs.h, which is not exported to userspace */
#define UPIU_TRANSACTION_QUERY_REQ	0x16
#define UPIU_QUERY_FUNC_READ		0x01
#define UPIU_QUERY_FUNC_WRITE		0x81
#define UPIU_QUERY_OPCODE_READ_ATTR	0x03
#define UPIU_QUERY_OPCODE_WRITE_ATTR	0x04
#define QUERY_ATTR_IDN_BOOT_LU_EN	0x00

struct gpt_header {
	uint64_t signature;
	uint32_t revision;
	uint32_t header_size;
	uint32_t header_crc32;
	uint32_t reserved1;
	uint64_t my_lba;
	uint64_t alternate_lba;
	uint64_t first_usable_lba;
	uint64_t last_usable_lba;
	uint8_t disk_guid[16];
	uint64_t partition_entry_lba;
	uint32_t num_partition_entries;
	uint32_t sizeof_partition_entry;
	uint32_t partition_entry_array_crc32;
} __attribute__((packed));

struct gpt_entry {
	uint8_t type_guid[16];
	uint8_t unique_guid[16];
	uint64_t first_lba;
	uint64_t last_lba;
	uint64_t attributes;
	uint16_t name[NAME_LEN];
} __attribute__((packed));

struct disk {
	char path[32];
	int fd;
	unsigned int ss;
	uint8_t *hdr;
	uint8_t *bhdr;
	struct gpt_entry *pte;
	uint32_t count;
	bool dirty;
	bool backup_stale;
};

static struct disk disks[MAX_DISKS];
static int ndisks;

static uint32_t crc32(const void *buf, size_t len)
{
	const uint8_t *p = buf;
	uint32_t crc = 0xffffffff;
	int k;

	while (len--) {
		crc ^= *p++;
		for (k = 0; k < 8; k++)
			crc = (crc >> 1) ^ (0xedb88320 & -(crc & 1));
	}
	return ~crc;
}

static struct gpt_header *H(uint8_t *buf)
{
	return (struct gpt_header *)buf;
}

static void entry_name(const struct gpt_entry *e, char *buf)
{
	int i;

	for (i = 0; i < NAME_LEN; i++) {
		uint16_t c = le16toh(e->name[i]);

		buf[i] = c < 0x80 ? c : '?';
		if (!c)
			break;
	}
	buf[NAME_LEN] = '\0';
}

static uint64_t get_attr(const struct gpt_entry *e)
{
	return le64toh(e->attributes);
}

static void set_attr(struct disk *d, struct gpt_entry *e, uint64_t attr)
{
	if (get_attr(e) == attr)
		return;
	e->attributes = htole64(attr);
	d->dirty = true;
}

static int read_blocks(struct disk *d, uint64_t lba, void *buf, size_t len)
{
	return pread(d->fd, buf, len, (off_t)(lba * d->ss)) == (ssize_t)len ? 0 : -EIO;
}

static int write_blocks(struct disk *d, uint64_t lba, const void *buf, size_t len)
{
	return pwrite(d->fd, buf, len, (off_t)(lba * d->ss)) == (ssize_t)len ? 0 : -EIO;
}

static bool header_ok(struct gpt_header *h, struct disk *d, uint64_t lba)
{
	uint32_t size = le32toh(h->header_size);
	uint32_t crc = le32toh(h->header_crc32);
	bool ok;

	if (le64toh(h->signature) != GPT_SIGNATURE || le64toh(h->my_lba) != lba ||
	    size < 92 || size > d->ss ||
	    le32toh(h->sizeof_partition_entry) != sizeof(struct gpt_entry) ||
	    le32toh(h->num_partition_entries) == 0 ||
	    le32toh(h->num_partition_entries) > 1024)
		return false;

	h->header_crc32 = 0;
	ok = crc32(h, size) == crc;
	h->header_crc32 = htole32(crc);
	return ok;
}

static size_t entries_bytes(struct disk *d)
{
	size_t bytes = d->count * sizeof(struct gpt_entry);

	return (bytes + d->ss - 1) / d->ss * d->ss;
}

/* Reads whole blocks so blocks shared with nothing else are written back intact */
static struct gpt_entry *read_entries(struct disk *d, struct gpt_header *h)
{
	struct gpt_entry *pte = calloc(1, entries_bytes(d));

	if (!pte)
		return NULL;
	if (read_blocks(d, le64toh(h->partition_entry_lba), pte, entries_bytes(d)) ||
	    crc32(pte, d->count * sizeof(struct gpt_entry)) !=
	    le32toh(h->partition_entry_array_crc32)) {
		free(pte);
		return NULL;
	}
	return pte;
}

static void free_gpt(struct disk *d)
{
	free(d->hdr);
	free(d->bhdr);
	free(d->pte);
	d->hdr = d->bhdr = NULL;
	d->pte = NULL;
}

/* The entry array must lie outside the usable area and before the backup header */
static bool entries_placed_ok(struct disk *d, struct gpt_header *h, bool backup)
{
	uint64_t lba = le64toh(h->partition_entry_lba);
	uint64_t end = lba + entries_bytes(d) / d->ss;

	if (backup)
		return lba > le64toh(h->last_usable_lba) && end <= le64toh(h->my_lba);
	return lba > le64toh(h->my_lba) && end <= le64toh(h->first_usable_lba);
}

/*
 * Returns 0, -ENOENT if the disk has no GPT, or another error if it is bad.
 * Like ABL and the kernel, the primary GPT is authoritative. ABL does not
 * always keep the backup entries in sync (they can differ or fail their CRC),
 * so a stale backup is accepted and rewritten from the primary on the next
 * write, unless @strict is set to verify a write.
 */
static int load_gpt(struct disk *d, bool strict)
{
	struct gpt_entry *bpte;
	uint64_t alt;

	d->hdr = calloc(1, d->ss);
	d->bhdr = calloc(1, d->ss);
	if (!d->hdr || !d->bhdr)
		return -ENOMEM;

	if (read_blocks(d, 1, d->hdr, d->ss))
		return -EIO;
	if (le64toh(H(d->hdr)->signature) != GPT_SIGNATURE)
		return -ENOENT;
	if (!header_ok(H(d->hdr), d, 1)) {
		fprintf(stderr, "%s: bad primary GPT header\n", d->path);
		return -EINVAL;
	}
	d->count = le32toh(H(d->hdr)->num_partition_entries);

	if (!entries_placed_ok(d, H(d->hdr), false)) {
		fprintf(stderr, "%s: bad primary GPT layout\n", d->path);
		return -EINVAL;
	}

	alt = le64toh(H(d->hdr)->alternate_lba);
	if (read_blocks(d, alt, d->bhdr, d->ss) || !header_ok(H(d->bhdr), d, alt) ||
	    le32toh(H(d->bhdr)->num_partition_entries) != d->count ||
	    le64toh(H(d->bhdr)->alternate_lba) != 1 ||
	    !entries_placed_ok(d, H(d->bhdr), true)) {
		fprintf(stderr, "%s: bad backup GPT header\n", d->path);
		return -EINVAL;
	}

	d->pte = read_entries(d, H(d->hdr));
	if (!d->pte) {
		fprintf(stderr, "%s: bad primary GPT entries\n", d->path);
		return -EINVAL;
	}

	bpte = read_entries(d, H(d->bhdr));
	d->backup_stale = !bpte ||
		memcmp(bpte, d->pte, d->count * sizeof(struct gpt_entry));
	free(bpte);
	if (strict && d->backup_stale) {
		fprintf(stderr, "%s: backup GPT does not match the primary\n", d->path);
		return -EINVAL;
	}
	return 0;
}

/* Whole disks of the UFS controller: /sys/block/sdX -> .../<addr>.ufshc/... */
static bool is_ufs_disk(const char *name)
{
	char link[PATH_MAX], target[PATH_MAX];

	snprintf(link, sizeof(link), "/sys/block/%s", name);
	if (!realpath(link, target))
		return false;
	return strstr(target, "ufshc") != NULL;
}

static int load_all(bool rw)
{
	glob_t g;
	size_t i;
	int ret = 0;

	if (glob("/sys/block/sd*", 0, NULL, &g)) {
		fprintf(stderr, "No SCSI disks found\n");
		return -ENODEV;
	}
	for (i = 0; i < g.gl_pathc && ndisks < MAX_DISKS; i++) {
		const char *name = strrchr(g.gl_pathv[i], '/') + 1;
		struct disk *d = &disks[ndisks];
		int ss;

		if (!is_ufs_disk(name))
			continue;
		memset(d, 0, sizeof(*d));
		snprintf(d->path, sizeof(d->path), "/dev/%s", name);
		d->fd = open(d->path, (rw ? O_RDWR : O_RDONLY) | O_CLOEXEC);
		if (d->fd < 0) {
			ret = -errno;
			fprintf(stderr, "%s: %s\n", d->path, strerror(errno));
			break;
		}
		if (ioctl(d->fd, BLKSSZGET, &ss) || ss < 512) {
			close(d->fd);
			continue;
		}
		d->ss = ss;

		ret = load_gpt(d, false);
		if (ret == -ENOENT) {
			free_gpt(d);
			close(d->fd);
			ret = 0;
			continue;
		}
		ndisks++;
		if (ret)
			break;
	}
	globfree(&g);
	if (!ret && !ndisks) {
		fprintf(stderr, "No GPT on the UFS disks found\n");
		ret = -ENODEV;
	}
	return ret;
}

static void close_all(void)
{
	int i;

	for (i = 0; i < ndisks; i++) {
		free_gpt(&disks[i]);
		close(disks[i].fd);
	}
	ndisks = 0;
}

static int write_copy(struct disk *d, uint8_t *buf, uint32_t pte_crc)
{
	struct gpt_header *h = H(buf);

	h->partition_entry_array_crc32 = htole32(pte_crc);
	h->header_crc32 = 0;
	h->header_crc32 = htole32(crc32(h, le32toh(h->header_size)));

	if (write_blocks(d, le64toh(h->partition_entry_lba), d->pte, entries_bytes(d)) ||
	    write_blocks(d, le64toh(h->my_lba), buf, d->ss))
		return -EIO;
	return 0;
}

static int write_dirty(void)
{
	int i;

	for (i = 0; i < ndisks; i++) {
		struct disk *d = &disks[i];
		struct disk check;
		uint32_t crc;
		int ret;

		if (!d->dirty)
			continue;
		crc = crc32(d->pte, d->count * sizeof(struct gpt_entry));
		if (write_copy(d, d->hdr, crc) || write_copy(d, d->bhdr, crc) ||
		    fsync(d->fd)) {
			fprintf(stderr, "%s: GPT write failed\n", d->path);
			return -EIO;
		}
		d->dirty = false;
		d->backup_stale = false;

		/* Drop the cached blocks so the check reads the device */
		ioctl(d->fd, BLKFLSBUF, 0);
		check = *d;
		check.hdr = check.bhdr = NULL;
		check.pte = NULL;
		ret = load_gpt(&check, true);
		if (!ret && memcmp(check.pte, d->pte, d->count * sizeof(struct gpt_entry)))
			ret = -EIO;
		free_gpt(&check);
		if (ret) {
			fprintf(stderr, "%s: GPT verification after write failed\n", d->path);
			return -EIO;
		}
	}
	return 0;
}

static struct gpt_entry *find_part(const char *name, struct disk **dp)
{
	char buf[NAME_LEN + 1];
	uint32_t j;
	int i;

	for (i = 0; i < ndisks; i++) {
		for (j = 0; j < disks[i].count; j++) {
			entry_name(&disks[i].pte[j], buf);
			if (!strcmp(buf, name)) {
				if (dp)
					*dp = &disks[i];
				return &disks[i].pte[j];
			}
		}
	}
	return NULL;
}

static struct gpt_entry *boot_part(char slot, struct disk **dp)
{
	char name[] = "boot_x";

	name[5] = slot;
	return find_part(name, dp);
}

/* Like ABL's GetActiveSlot(): the active boot slot with the highest priority */
static char active_slot(void)
{
	const char slots[] = { 'a', 'b' };
	uint64_t best = 0;
	char found = 0;
	int i;

	for (i = 0; i < 2; i++) {
		struct gpt_entry *e = boot_part(slots[i], NULL);
		uint64_t prio;

		if (!e)
			return 0;
		prio = (get_attr(e) & ATT_PRIORITY) >> ATT_PRIORITY_BIT;
		if ((get_attr(e) & ATT_ACTIVE) && prio > best) {
			best = prio;
			found = slots[i];
		}
	}
	return found;
}

/* Swap the type GUIDs of all <name>_a/<name>_b pairs (ABL SwitchPtnSlots()) */
static void swap_slot_guids(void)
{
	char name[NAME_LEN + 1];
	uint32_t j;
	int i;

	for (i = 0; i < ndisks; i++) {
		for (j = 0; j < disks[i].count; j++) {
			struct gpt_entry *ea = &disks[i].pte[j], *eb;
			struct disk *db;
			uint8_t tmp[16];
			size_t len;

			entry_name(ea, name);
			len = strlen(name);
			if (len < 3 || strcmp(name + len - 2, "_a"))
				continue;
			name[len - 1] = 'b';
			eb = find_part(name, &db);
			if (!eb)
				continue;

			memcpy(tmp, ea->type_guid, 16);
			memcpy(ea->type_guid, eb->type_guid, 16);
			memcpy(eb->type_guid, tmp, 16);
			disks[i].dirty = true;
			db->dirty = true;
		}
	}
}

/* Set the active flag on the partitions of the new slot only (MarkPtnActive()) */
static void mark_slot_active(char slot)
{
	char name[NAME_LEN + 1];
	uint32_t j;
	int i;

	for (i = 0; i < ndisks; i++) {
		for (j = 0; j < disks[i].count; j++) {
			struct gpt_entry *e = &disks[i].pte[j];
			size_t len;

			entry_name(e, name);
			if (!name[0])
				continue;
			len = strlen(name);
			if (len >= 2 && name[len - 2] == '_' && name[len - 1] == slot)
				set_attr(&disks[i], e, get_attr(e) | ATT_ACTIVE);
			else
				set_attr(&disks[i], e, get_attr(e) & ~ATT_ACTIVE);
		}
	}
}

/* Read or write bBootLunEn through the UFS BSG node */
static int ufs_boot_lun(bool write, uint32_t *lun)
{
	struct ufs_bsg_request req;
	struct ufs_bsg_reply rep;
	struct sg_io_v4 io;
	uint8_t response;
	glob_t g;
	int fd, ret = 0;

	if (glob("/dev/bsg/ufs-bsg*", 0, NULL, &g)) {
		fprintf(stderr, "No UFS BSG node; the kernel needs CONFIG_SCSI_UFS_BSG\n");
		return -ENODEV;
	}
	fd = open(g.gl_pathv[0], O_RDWR | O_CLOEXEC);
	if (fd < 0) {
		ret = -errno;
		fprintf(stderr, "%s: %s\n", g.gl_pathv[0], strerror(errno));
		globfree(&g);
		return ret;
	}
	globfree(&g);

	memset(&req, 0, sizeof(req));
	memset(&rep, 0, sizeof(rep));
	req.msgcode = UPIU_TRANSACTION_QUERY_REQ;
	/* Byte 0: transaction type; byte 5: query function */
	req.upiu_req.header.dword_0 = htobe32(UPIU_TRANSACTION_QUERY_REQ << 24);
	req.upiu_req.header.dword_1 =
		htobe32((write ? UPIU_QUERY_FUNC_WRITE : UPIU_QUERY_FUNC_READ) << 16);
	req.upiu_req.qr.opcode = write ? UPIU_QUERY_OPCODE_WRITE_ATTR :
					 UPIU_QUERY_OPCODE_READ_ATTR;
	req.upiu_req.qr.idn = QUERY_ATTR_IDN_BOOT_LU_EN;
	if (write)
		req.upiu_req.qr.value = htobe32(*lun);

	memset(&io, 0, sizeof(io));
	io.guard = 'Q';
	io.protocol = BSG_PROTOCOL_SCSI;
	io.subprotocol = BSG_SUB_PROTOCOL_SCSI_TRANSPORT;
	io.request_len = sizeof(req);
	io.request = (uintptr_t)&req;
	io.max_response_len = sizeof(rep);
	io.response = (uintptr_t)&rep;
	io.timeout = 30000;

	if (ioctl(fd, SG_IO, &io)) {
		ret = -errno;
		fprintf(stderr, "UFS query failed: %s\n", strerror(errno));
	} else {
		/* Byte 6: query response code */
		response = (be32toh(rep.upiu_rsp.header.dword_1) >> 8) & 0xff;
		if (rep.result || response) {
			fprintf(stderr, "UFS query failed (result %d, response 0x%x)\n",
				rep.result, response);
			ret = -EIO;
		} else if (!write) {
			*lun = be32toh(rep.upiu_rsp.qr.value);
		}
	}
	close(fd);
	return ret;
}

/* Make the UFS boot LU (which XBL copy runs) match the slot */
static int sync_boot_lun(char slot)
{
	uint32_t lun, want;
	int ret;

	ret = ufs_boot_lun(false, &lun);
	if (ret)
		return ret;
	/* Like ABL, only switch between Boot LU A (1) and Boot LU B (2) */
	if (lun != 1 && lun != 2)
		return 0;
	want = slot == 'a' ? 1 : 2;
	if (lun == want)
		return 0;

	printf("Switching the UFS boot LU from %u to %u\n", lun, want);
	ret = ufs_boot_lun(true, &want);
	if (!ret)
		ret = ufs_boot_lun(false, &lun);
	if (!ret && lun != want)
		ret = -EIO;
	return ret;
}

static void print_slot(char slot)
{
	struct gpt_entry *e = boot_part(slot, NULL);
	uint64_t a;

	if (!e)
		return;
	a = get_attr(e);
	printf("slot %c: priority %llu, active %d, retries %llu, successful %d, unbootable %d\n",
	       slot, (unsigned long long)((a & ATT_PRIORITY) >> ATT_PRIORITY_BIT),
	       !!(a & ATT_ACTIVE), (unsigned long long)((a & ATT_RETRY) >> ATT_RETRY_BIT),
	       !!(a & ATT_SUCCESSFUL), !!(a & ATT_UNBOOTABLE));
}

static int do_status(void)
{
	char cur = active_slot();
	uint32_t lun;
	int i;

	printf("current slot: %c\n", cur ? cur : '?');
	print_slot('a');
	print_slot('b');
	if (!ufs_boot_lun(false, &lun))
		printf("UFS boot LU: %u\n", lun);
	for (i = 0; i < ndisks; i++)
		if (disks[i].backup_stale)
			printf("%s: backup GPT is stale, the next change rewrites it\n",
			       disks[i].path);
	return 0;
}

static int do_set_active(char slot)
{
	char cur = active_slot();
	char other = slot == 'a' ? 'b' : 'a';
	struct disk *dn, *dot;
	struct gpt_entry *en = boot_part(slot, &dn);
	struct gpt_entry *eo = boot_part(other, &dot);
	uint32_t lun;
	uint64_t a;

	if (!en || !eo) {
		fprintf(stderr, "boot_a/boot_b not found\n");
		return -ENOENT;
	}

	/* Fail before touching the GPT if the boot LU cannot be switched later */
	if (ufs_boot_lun(false, &lun))
		return -EIO;

	a = get_attr(en);
	a |= ATT_PRIORITY | ATT_ACTIVE | ATT_RETRY;
	a &= ~(ATT_UNBOOTABLE | ATT_SUCCESSFUL);
	set_attr(dn, en, a);

	a = get_attr(eo) & ~(ATT_PRIORITY | ATT_ACTIVE);
	a |= (uint64_t)(MAX_PRIORITY - 1) << ATT_PRIORITY_BIT;
	set_attr(dot, eo, a);

	if (cur != slot) {
		swap_slot_guids();
		mark_slot_active(slot);
	}

	if (write_dirty())
		return -EIO;

	if (sync_boot_lun(slot)) {
		fprintf(stderr, "WARNING: the GPT selects slot %c but the UFS boot LU was not switched\n",
			slot);
		return -EIO;
	}

	printf("Active slot: %c\n", slot);
	return 0;
}

static int do_mark_successful(void)
{
	char cur = active_slot();
	struct gpt_entry *e;
	struct disk *d;

	if (!cur) {
		fprintf(stderr, "No active slot\n");
		return -ENOENT;
	}
	e = boot_part(cur, &d);
	set_attr(d, e, (get_attr(e) | ATT_SUCCESSFUL) & ~ATT_UNBOOTABLE);
	if (!d->dirty)
		return 0;
	printf("Marking slot %c successful\n", cur);
	return write_dirty();
}

static int usage(void)
{
	fprintf(stderr,
		"Usage: marble-abslot status\n"
		"       marble-abslot set_active <a|b|other>\n"
		"       marble-abslot mark_successful\n");
	return 2;
}

int main(int argc, char **argv)
{
	bool status;
	char slot = 0;
	int ret;

	if (argc == 2 && !strcmp(argv[1], "status"))
		status = true;
	else if ((argc == 2 && !strcmp(argv[1], "mark_successful")) ||
		 (argc == 3 && !strcmp(argv[1], "set_active")))
		status = false;
	else
		return usage();

	if (argc == 3) {
		if (!strcmp(argv[2], "a") || !strcmp(argv[2], "b"))
			slot = argv[2][0];
		else if (strcmp(argv[2], "other"))
			return usage();
	}

	if (load_all(!status)) {
		close_all();
		return 1;
	}

	if (status) {
		ret = do_status();
	} else if (argc == 2) {
		ret = do_mark_successful();
	} else {
		if (!slot)
			slot = active_slot() == 'a' ? 'b' : 'a';
		ret = do_set_active(slot);
	}

	close_all();
	return ret ? 1 : 0;
}
