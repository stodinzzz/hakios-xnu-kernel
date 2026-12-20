/*
 * hakios_cpif.c -- data plane cellulaire pour le modem Samsung Shannon S5300 (husky / Pixel 8 Pro,
 * Tensor G3 zuma), pendant cpif du hakios_ipa.c Qualcomm (QMAP/IPA).
 *
 * Chemin des paquets IP (d'après le driver GPL google-modules/radio/samsung/s5300, branche
 * android-gs-akita-android16, cloné localement) :
 *   - les tampons vivent dans cp_rmem_1 (0xe8000000, 32 Mo, "packet processor");
 *   - l'AP poste des descripteurs UL (struct pktproc_desc_ul) dans un ring en cp_rmem_1 et sonne
 *     la doorbell PCIe (pci_db_addr = 0x14e60000, lu dans le DTBO husky, identical akita) ;
 *   - le CP dépose des descripteurs DL (struct pktproc_desc_sktbuf) que l'AP poll;
 *   - le canal réseau (rmnet/PDP) a son lcid (SIPC_CH_ID_PDP_0), poser dans desc->lcid.
 *
 * Le plan de contrôle (attachement PDP, registration) reste dans le driver modem du device
 * (hakios.akita_modem.c, SIT) : hakios_cpif_data_setup() le déclenche via hakios_modem_attach().
 *
 * Board facts (DTBO husky == akita, vérifiés 2026-12-20) : cp_rmem 0xea400000/12Mo,
 * cp_msi_rmem 0xf6200000/1 page, cp_rmem_1 0xe8000000/32Mo, PCIe ch0, doorbell 0x14e60000.
 *
 * Les offsets exacts de pktproc_info_v2 dans le bloc de contrôle cp_rmem sont lus à runtime
 * (le modem les publie au handshake) — marqués RUNTIME ci-dessous.
 */
#include <board/cpif.h>
#include <board/net.h>
#include <kern/locks.h>
#include <libkern/libkern.h>
#include <pexpert/pexpert.h>
#include <sys/kpi_mbuf.h>
#include <sys/systm.h>

#define CPIF_RMEM_PHYS     0xea400000ULL   /* cp_rmem : control words + queues IPC */
#define CPIF_RMEM_SIZE     0x00c00000u
#define CPIF_MSI_PHYS      0xf6200000ULL   /* cp_msi_rmem */
#define CPIF_PKTPROC_PHYS  0xe8000000ULL   /* cp_rmem_1 : packet processor, tampons + rings */
#define CPIF_PKTPROC_SIZE  0x02000000u
#define CPIF_DB_PHYS       0x14e60000u     /* pci_db_addr (DTBO husky) : doorbell */

#define CPIF_NET_LCID      0x32            /* SIPC_CH_ID_PDP_0 — à confirmer au dump runtime */
#define CPIF_UL_QUEUE      0               /* queue pktproc UL utilisée pour le net */
#define CPIF_DL_QUEUE      0
#define CPIF_NUM_DESC      64
#define CPIF_MAX_PKT       1514
#define CPIF_PADDING       4               /* CP_PADDING du driver GPL */

/* struct pktproc_desc_ul — conforme à link_tx_pktproc.h (GPL) */
struct cpif_desc_ul {
	uint32_t data_size:20, reserve1:12;
	uint32_t total_pkt_size:20, reserve2:12;
	uint64_t sktbuf_point:36, reserve3:12, ap2cp_pbp_info:16;
	uint32_t last_desc:1, reserve4:31;
	uint32_t hw_set:1, seg_on:1, reserve5:2, segment:2, reserve6:2, lcid:8, ap2cp_info_pp:16;
	uint32_t reserve7;
	uint32_t reserve8;
} __packed;

/* struct pktproc_desc_sktbuf — conforme à link_rx_pktproc.h (GPL), mode RX */
struct cpif_desc_dl {
	uint64_t cp_data_paddr:36, reserved0:4, control:8, status:8, lro:5, clat:2, reserved1:1;
	uint16_t length;
	uint16_t filter_result;
	uint16_t information;
	uint8_t channel_id;
	uint8_t reserved2:4, itg:2, reserved3:2;
} __packed;

struct cpif_queue {
	struct cpif_desc_ul *ul_desc;      /* ring UL en cp_rmem_1 */
	struct cpif_desc_dl *dl_desc;      /* ring DL */
	uint8_t *ul_buff;                  /* tampons UL */
	uint32_t fore_ptr, done_ptr;       /* pointeurs circulaires */
	uint32_t num_desc, max_pkt;
};

static LCK_GRP_DECLARE(cpif_lock_group, "hakios-cpif");
static LCK_MTX_DECLARE(cpif_lock, &cpif_lock_group);
static volatile uint8_t *cpif_rmem;        /* cp_rmem */
static volatile uint8_t *cpif_pktproc;     /* cp_rmem_1 */
static volatile uint8_t *cpif_db;          /* doorbell PCIe (BAR mappée) */
static struct cpif_queue cpif_net_q;
static bool cpif_up;
static struct { uint64_t to_modem, from_modem, dropped; } cpif_count;

/* RUNTIME: offsets du pktproc_info_v2 dans cp_rmem — publiés par le modem au handshake.
 * Le driver modem (hakios.akita_modem.c, étape 6) les lit ; ici on les reprend via extern. */
extern void hakios_modem_pktproc_info(uint32_t *ul_ring_off, uint32_t *dl_ring_off,
    uint32_t *ul_buff_off, uint32_t *info_off);   /* driver modem husky */
extern bool hakios_modem_data_attach(const char *apn);   /* driver modem husky : SIT_SET_INITIAL_ATTACH_APN */

static inline void cpif_doorbell(uint32_t val)
{
	if (cpif_db) *(volatile uint32_t *)cpif_db = val;
}

bool hakios_cpif_data_setup(void)
{
	uint32_t ul_off, dl_off, buf_off, info_off;
	cpif_rmem = (volatile uint8_t *)phystokv(CPIF_RMEM_PHYS);
	cpif_pktproc = (volatile uint8_t *)phystokv(CPIF_PKTPROC_PHYS);
	cpif_db = (volatile uint8_t *)phystokv(CPIF_DB_PHYS);
	if (!cpif_rmem || !cpif_pktproc) {
		printf("cpif: cp_rmem/pktproc non mappés\n");
		return false;
	}
	/* RUNTIME: hakios_modem_pktproc_info() donne les offsets lus dans cp_rmem après le handshake */
	hakios_modem_pktproc_info(&ul_off, &dl_off, &buf_off, &info_off);
	struct cpif_queue *q = &cpif_net_q;
	q->ul_desc = (struct cpif_desc_ul *)(cpif_pktproc + ul_off);
	q->dl_desc = (struct cpif_desc_dl *)(cpif_pktproc + dl_off);
	q->ul_buff = (uint8_t *)(cpif_pktproc + buf_off);
	q->num_desc = CPIF_NUM_DESC;
	q->max_pkt = CPIF_MAX_PKT;
	q->fore_ptr = q->done_ptr = 0;
	/* PDP attach: ouvre la session data côté modem (SIT), APN par défaut opérateur */
	hakios_modem_data_attach(NULL);
	cpif_up = true;
	printf("cpif: data path up (ul@%x dl@%x buf@%x)\n", ul_off, dl_off, buf_off);
	return true;
}

bool hakios_cpif_data_ready(void) { return cpif_up; }

void hakios_cpif_data_stop(bool leaving)
{
	lck_mtx_lock(&cpif_lock);
	cpif_up = false;
	lck_mtx_unlock(&cpif_lock);
	(void)leaving;
}

static uint32_t buf_off_of(struct cpif_queue *q) { return (uint32_t)((uint8_t *)q->ul_buff - (uint8_t *)cpif_pktproc); }

bool hakios_cpif_transmit(uint8_t mux, const void *packet, size_t length)
{
	struct cpif_queue *q = &cpif_net_q;
	struct cpif_desc_ul *desc;
	uint32_t idx;
	bool ok = false;

	lck_mtx_lock(&cpif_lock);
	if (!cpif_up || mux != 0 || length < 20 || length > CPIF_MAX_PKT) {
		cpif_count.dropped++;
		goto out;
	}
	idx = q->done_ptr % q->num_desc;
	/* copie du paquet IP dans le tampon UL */
	memcpy(q->ul_buff + idx * q->max_pkt, packet, length);
	desc = &q->ul_desc[idx];
	memset(desc, 0, sizeof(*desc));
	desc->sktbuf_point = CPIF_PKTPROC_PHYS + (buf_off_of(q) + idx * q->max_pkt); /* addr CP */
	desc->data_size = (uint32_t)length + CPIF_PADDING;
	desc->total_pkt_size = desc->data_size;
	desc->last_desc = 1;
	desc->lcid = CPIF_NET_LCID;
	q->done_ptr = (q->done_ptr + 1) % q->num_desc;
	cpif_doorbell(1 << CPIF_UL_QUEUE);   /* sonne la porte UL pktproc */
	cpif_count.to_modem++;
	ok = true;
out:
	lck_mtx_unlock(&cpif_lock);
	return ok;
}

unsigned hakios_cpif_poll(void (*receive)(uint8_t mux, const uint8_t *packet, size_t length))
{
	struct cpif_queue *q = &cpif_net_q;
	unsigned n = 0;
	lck_mtx_lock(&cpif_lock);
	if (cpif_up) {
		uint32_t idx = q->fore_ptr % q->num_desc;
		struct cpif_desc_dl *d = &q->dl_desc[idx];
		while (d->status != 0 && n < 32) {   /* desc prêt côté CP */
			if (d->channel_id == CPIF_NET_LCID && d->length >= 20) {
				uint64_t paddr = d->cp_data_paddr;
				uint8_t *pkt = (uint8_t *)phystokv(paddr);
				if (pkt) receive(0, pkt, d->length);
			}
			d->status = 0;
			q->fore_ptr = (q->fore_ptr + 1) % q->num_desc;
			idx = q->fore_ptr % q->num_desc;
			d = &q->dl_desc[idx];
			n++;
		}
		cpif_count.from_modem += n;
	}
	lck_mtx_unlock(&cpif_lock);
	return n;
}

void hakios_cpif_status(char *to, size_t size)
{
	snprintf(to, size, "cpif up=%d ul_done=%u dl_fore=%u to=%llu from=%llu dropped=%llu",
	    cpif_up, cpif_net_q.done_ptr, cpif_net_q.fore_ptr,
	    cpif_count.to_modem, cpif_count.from_modem, cpif_count.dropped);
}
