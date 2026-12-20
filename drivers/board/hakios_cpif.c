/*
 * hakios_cpif.c -- cellular data path for the Samsung Shannon S5300 modem (husky / Pixel 8 Pro,
 * Tensor G3 zuma), the cpif counterpart of hakios_ipa.c (Qualcomm IPA/QMAP).
 *
 * Control plane (SIM, registration, APN attach, signal) lives in the device driver
 * (devices/husky/drivers/modem/hakios.husky_modem.c, SIT protocol, ported from akita).
 * This file is only the IP data plane: it moves packets between the cp_rmem shared memory
 * rings and cell.c's en1 interface.
 *
 * Frame format and ring layout follow Google's GPL driver (kernel/google-modules/radio/samsung/s5300:
 * s51xx_pcie.c, link_device_memory*.c, cpif_netrx_mng.c). Board addresses are identical to akita
 * on zuma (verified in the husky DTBO): cp_rmem 0xea400000/12MB, cp_msi_rmem 0xf6200000,
 * cp_rmem_1 0xe8000000/32MB, PCIe ch0, doorbell 0x14e60000, modem 144d:a5a5.
 *
 * Status: skeleton wired into cell.c behind CONFIG_HAKIOS_CELL_CPIF; ring/doorbell details to be
 * filled from the GPL driver when the modem link is up on hardware.
 */
#include <board/cpif.h>
#include <board/net.h>
#include <kern/locks.h>
#include <libkern/libkern.h>
#include <pexpert/pexpert.h>
#include <sys/kpi_mbuf.h>
#include <sys/systm.h>

#define CPIF_RMEM_PHYS     0xea400000ULL   /* cp_rmem: control words + queues */
#define CPIF_RMEM_SIZE     0x00c00000u
#define CPIF_MSI_PHYS      0xf6200000ULL   /* cp_msi_rmem: the modem's MSI page */
#define CPIF_PKTPROC_PHYS  0xe8000000ULL   /* cp_rmem_1: the packet processor, 32 MB */
#define CPIF_DB_PHYS       0x14e60000u     /* pci_db_addr: the doorbell */
#define CPIF_NET_MUX       0               /* the net channel cell.c uses */

static LCK_GRP_DECLARE(cpif_lock_group, "hakios-cpif");
static LCK_MTX_DECLARE(cpif_lock, &cpif_lock_group);
static volatile uint8_t *cpif_rmem;
static bool cpif_up;
static struct { uint64_t to_modem, from_modem, dropped; } cpif_count;

bool hakios_cpif_data_setup(void)
{
	/* Map cp_rmem and the packet processor out of the reserved-memory the DTBO gives (same as akita). */
	cpif_rmem = (volatile uint8_t *)phystokv(CPIF_RMEM_PHYS);
	if (cpif_rmem == NULL) {
		printf("cpif: cp_rmem 0x%llx not mapped\n", CPIF_RMEM_PHYS);
		return false;
	}
	/* TODO: init the cpif UL/DL rings and the net channel from the GPL link_device_memory*.c layout,
	 *       then bring the PCIe link up (the modem driver does that before data). */
	cpif_up = true;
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

bool hakios_cpif_transmit(uint8_t mux, const void *packet, size_t length)
{
	/* TODO: frame the IP packet with the cpif net TX header, push on the UL ring, ring the doorbell. */
	lck_mtx_lock(&cpif_lock);
	bool ok = cpif_up && mux == CPIF_NET_MUX && length >= 20 && length <= 1514;
	if (ok) cpif_count.to_modem++; else cpif_count.dropped++;
	lck_mtx_unlock(&cpif_lock);
	return ok;
}

unsigned hakios_cpif_poll(void (*receive)(uint8_t mux, const uint8_t *packet, size_t length))
{
	/* TODO: drain the DL ring, unframe the cpif net header, call receive(CPIF_NET_MUX, pkt, len). */
	unsigned n = 0;
	lck_mtx_lock(&cpif_lock);
	if (cpif_up) { /* no packets yet in the skeleton */ }
	lck_mtx_unlock(&cpif_lock);
	return n;
}

void hakios_cpif_status(char *to, size_t size)
{
	snprintf(to, size, "cpif up=%d to_modem=%llu from_modem=%llu dropped=%llu",
	    cpif_up, cpif_count.to_modem, cpif_count.from_modem, cpif_count.dropped);
}
