# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 Halhadus <eneshakans45@proton.me>
include(`audioreach/audioreach.m4')dnl
include(`audioreach/tokens.m4')dnl
include(`audioreach/subgraph.m4')dnl
include(`audioreach/container.m4')dnl
include(`audioreach/module_wrsh.m4')dnl
include(`audioreach/module_rdsh.m4')dnl
include(`audioreach/module_pcmdec.m4')dnl
include(`audioreach/module_pcmenc.m4')dnl
include(`audioreach/module_pcmcnv.m4')dnl
include(`audioreach/module_mfc.m4')dnl
include(`audioreach/module_vol_ctrl.m4')dnl
include(`audioreach/module_codec_dma.m4')dnl
include(`audioreach/module_log.m4')dnl
include(`util/pcm.m4')dnl
include(`util/mixer.m4')dnl
include(`util/route.m4')dnl
undefine(`TX_CODEC_DMA_TX_3')dnl
undefine(`RX_CODEC_DMA_RX_0')dnl
undefine(`TERTIARY_TDM_RX_0')dnl

dnl Two playback front ends: 48 kHz, stereo, signed 16-bit PCM.
define(`MARBLE_PLAYBACK', `
define(`NAME_PREFIX', `stream$1')dnl
AR_PCM_PLAYBACK($1, S16_LE, 48000, 48000, 2, 2)
AR_SUBGRAPH(1, $1, $2, APM_SG_PERF_MODE_LOW_LATENCY, APM_SUB_GRAPH_DIRECTION_RX, APM_SUB_GRAPH_SID_AUDIO_PLAYBACK)
AR_CONTAINER(1, $2, APM_CONTAINER_TYPE_ID_GC, 8192, APM_CONT_GRAPH_POS_STREAM, APM_PROC_DOMAIN_ID_ADSP)
AR_MODULE_WRSH(1, 1, 1, $3, 0, 1, 1, 2, $1, eval($3 + 1))
AR_MODULE_PCMDEC(1, 1, 1, eval($3 + 1), 1, 1, 1, 2, PCM_INTERLEAVED, eval($3 + 2))
AR_MODULE_PCMCNV(1, 1, 1, eval($3 + 2), 1, 1, 1, 2, PCM_DEINTERLEAVED_UNPACKED, eval($3 + 3))
AR_MODULE_VOL_CTRL($1, 1, 1, eval($3 + 3), 1, 1, 1, 2, eval($3 + 4))
AR_MODULE_MFC(1, 1, 1, eval($3 + 4), 1, 1, 1, 2, NONE_IID)
STREAM_PLAYBACK_MIXER($1, 1)
SectionGraph."stream$1" {
    index "$1"
    lines [
        "stream$1.pcm_decoder1, , stream$1.wrsh_ep1"
        "stream$1.pcm_converter1, , stream$1.pcm_decoder1"
        "stream$1.vol_ctrl$1, , stream$1.pcm_converter1"
        "stream$1.mfc1, , stream$1.vol_ctrl$1"
    ]
}
')dnl
MARBLE_PLAYBACK(0, 0x4001, 0x6001)
MARBLE_PLAYBACK(1, 0x4002, 0x6010)

dnl Microphone capture: TX codec DMA -> MFC -> PCM converter/encoder -> host.
define(`NAME_PREFIX', `stream2')dnl
AR_PCM_CAPTURE(2, S16_LE, 48000, 48000, 1, 2)
AR_SUBGRAPH(1, 2, 0x4003, APM_SG_PERF_MODE_LOW_LATENCY, APM_SUB_GRAPH_DIRECTION_TX, APM_SUB_GRAPH_SID_AUDIO_RECORD)
AR_CONTAINER(1, 0x4003, APM_CONTAINER_TYPE_ID_GC, 8192, APM_CONT_GRAPH_POS_GLOBAL_DEV, APM_PROC_DOMAIN_ID_ADSP)
AR_MODULE_MFC(1, 1, 1, 0x6020, 1, 1, 1, 2, 0x6022)
AR_MODULE_PCMCNV(1, 1, 1, 0x6022, 1, 1, 1, 2, PCM_INTERLEAVED, 0x6023)
AR_MODULE_PCMENC(1, 1, 1, 0x6023, 1, 1, 1, 2, PCM_INTERLEAVED, 0x6024)
AR_MODULE_RDSH(1, 1, 1, 0x6024, 1, 0, 1, 0, 2, NONE_IID)
STREAM_DEVICE_CAPTURE_MIXER(2, ``TX_CODEC_DMA_TX_3'')
SectionGraph."capture" {
    index "1"
    lines [
        "stream2.mfc1, , MultiMedia3 Mixer"
        "stream2.pcm_converter1, , stream2.mfc1"
        "stream2.pcm_encoder1, , stream2.pcm_converter1"
        "stream2.rdsh_ep1, , stream2.pcm_encoder1"
    ]
}

dnl AW88263S playback on tertiary TDM0. The machine driver supplies 96 kHz
dnl backend timing and 32-bit slots; front-end sample format remains S16_LE.
define(`NAME_PREFIX', `device56')dnl
AR_SUBGRAPH(1, 56, 0x4006, APM_SG_PERF_MODE_LOW_LATENCY, APM_SUB_GRAPH_DIRECTION_TX, APM_SUB_GRAPH_SID_AUDIO_PLAYBACK)
AR_CONTAINER(1, 0x4006, APM_CONTAINER_TYPE_ID_GC, 4096, APM_CONT_GRAPH_POS_GLOBAL_DEV, APM_PROC_DOMAIN_ID_ADSP)
AR_MODULE_MFC(1, 1, 1, 0x6060, 1, 1, 1, 2, 0x6061)
SectionVendorTuples."device56.tdm_rx1_tuples" {
    tokens "audioreach_tokens"
    tuples."word.u32_data" {
        AR_TKN_U32_MODULE_ID "0x0700100e"
        AR_TKN_U32_MODULE_INSTANCE_ID "0x6061"
        AR_TKN_U32_MODULE_MAX_IP_PORTS "1"
        AR_TKN_U32_MODULE_MAX_OP_PORTS "0"
        AR_TKN_U32_MODULE_SRC_OP_PORT_ID "1"
        AR_TKN_U32_MODULE_DST_IN_PORT_ID "0"
        AR_TKN_U32_MODULE_SRC_INSTANCE_ID "0x6061"
        AR_TKN_U32_MODULE_DST_INSTANCE_ID "0"
        AR_TKN_U32_MODULE_HW_IF_TYPE "0"
        AR_TKN_U32_MODULE_HW_IF_IDX "2"
        AR_TKN_U32_MODULE_FMT_DATA "1"
        AR_TKN_U32_MODULE_SD_LINE_IDX "0"
    }
}
SectionData."device56.tdm_rx1_data" { tuples "device56.tdm_rx1_tuples" }
SectionWidget."device56.tdm_rx1" {
    index "1"
    type "aif_in"
    no_pm "true"
    stream_name "Tertiary TDM0 Playback"
    subseq "10"
    data [ "device56.sub_graph1_data" "device56.container1_data" "device56.tdm_rx1_data" ]
}
STREAM_DEVICE_PLAYBACK_MIXER(56, ``TERTIARY_TDM_RX_0'', ``MultiMedia1'', ``MultiMedia2'')
SectionGraph."speakers" {
    index "1"
    lines [
        "device56.mfc1, , TERTIARY_TDM_RX_0 Audio Mixer"
        "device56.tdm_rx1, , device56.mfc1"
        "Tertiary TDM0 Playback, , device56.tdm_rx1"
        "TERTIARY_TDM_RX_0 Audio Mixer, MultiMedia1, stream0.mfc1"
        "TERTIARY_TDM_RX_0 Audio Mixer, MultiMedia2, stream1.mfc1"
    ]
}

dnl WCD9385 microphone backend.
define(`NAME_PREFIX', `device120')dnl
AR_SUBGRAPH(1, 120, 0x4009, APM_SG_PERF_MODE_LOW_LATENCY, APM_SUB_GRAPH_DIRECTION_TX, APM_SUB_GRAPH_SID_AUDIO_RECORD)
AR_CONTAINER(1, 0x4009, APM_CONTAINER_TYPE_ID_GC, 8192, APM_CONT_GRAPH_POS_GLOBAL_DEV, APM_PROC_DOMAIN_ID_ADSP)
AR_MODULE_CODEC_DMA_TX(1, 1, 1, 0x6090, 0, 1, 1, 2, LPAIF_INTF_TYPE_RXTX, CODEC_INTF_IDX_TX3, DATA_FORMAT_FIXED_POINT, ``TX_CODEC_DMA_TX_3'', NONE_IID)
DEVICE_CAPTURE_MIXER(1, ``TX_CODEC_DMA_TX_3'')
SectionGraph."microphone" {
    index "1"
    lines [
        "device120.codec_dma_tx1, , TX_CODEC_DMA_TX_3 Capture"
        "MultiMedia3 Mixer, TX_CODEC_DMA_TX_3, device120.codec_dma_tx1"
    ]
}

dnl WCD9385 headphone backend.
define(`NAME_PREFIX', `device113')dnl
AR_SUBGRAPH(1, 113, 0x4007, APM_SG_PERF_MODE_LOW_LATENCY, APM_SUB_GRAPH_DIRECTION_TX, APM_SUB_GRAPH_SID_AUDIO_PLAYBACK)
AR_CONTAINER(1, 0x4007, APM_CONTAINER_TYPE_ID_GC, 8192, APM_CONT_GRAPH_POS_GLOBAL_DEV, APM_PROC_DOMAIN_ID_ADSP)
AR_MODULE_LOG(1, 1, 1, 0x6070, 1, 1, 1, 2, 0x19ab, 1, 0, 0x6071)
AR_MODULE_MFC(1, 1, 1, 0x6071, 1, 1, 1, 2, 0x6072)
AR_MODULE_CODEC_DMA_RX(1, 1, 1, 0x6072, 1, 0, 1, 0, LPAIF_INTF_TYPE_RXTX, CODEC_INTF_IDX_RX0, DATA_FORMAT_FIXED_POINT, ``RX_CODEC_DMA_RX_0'', NONE_IID)
STREAM_DEVICE_PLAYBACK_MIXER(113, ``RX_CODEC_DMA_RX_0'', ``MultiMedia1'', ``MultiMedia2'')
SectionGraph."headphones" {
    index "1"
    lines [
        "device113.logger1, , RX_CODEC_DMA_RX_0 Audio Mixer"
        "device113.mfc1, , device113.logger1"
        "device113.codec_dma_rx1, , device113.mfc1"
        "RX_CODEC_DMA_RX_0 Playback, , device113.codec_dma_rx1"
        "RX_CODEC_DMA_RX_0 Audio Mixer, MultiMedia1, stream0.mfc1"
        "RX_CODEC_DMA_RX_0 Audio Mixer, MultiMedia2, stream1.mfc1"
    ]
}
