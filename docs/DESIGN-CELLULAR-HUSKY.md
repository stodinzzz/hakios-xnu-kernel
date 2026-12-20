# Design 4G/5G sur Pixel 8 Pro (husky) -- 2026-12-20

## Etat des lieux (verifie dans les sources)

- Port akita (meme SoC zuma) : driver modem hakios.akita_modem.c (3393 l) boot le S5300 (PCIe ch0, fw depuis
  modem_a), handshake complet, radio online, barres de signal. Protocole SIT en-kernel (SIM, PIN, registration
  CS/PS, operateur, signal, APN, VoNR, radio power) via sysctls kern.hakios.cellular_*. Data/calls/SMS : pas faits.
- Noyau hakios : drivers/board/cell.c expose deja une interface cellulaire facon pdp_ip0 (en1, DHCP/ARP
  in-kernel) mais branchee sur QMI/IPA (modem Qualcomm). Le S5300 ne parle pas QMI.
- Reference GPL clonee : s5300-driver (cpif, cpif_netrx_mng.c = data path reseau du modem).

## Architecture (husky)

CommCenter/configd voient en1/pdp_ip0 (cell.c) ; cell.c a deux backends :
  A) QMI/IPA (Qualcomm, existant)
  B) cpif netrx (S5300, a faire)  <- husky
Control plane : hakios.akita_modem.c porte sur husky (SIT : SIM, registration, APN attach).

## Travaux

1. Porter le driver modem akita -> husky (pins/reserved-mem/PCIe ch0 identiques, lu dans DTBO husky).
2. Data plane cpif : cpif_netrx_mng -> interface en1 de cell.c ; PDP attach via SIT_SET_INITIAL_ATTACH_APN.
3. Control plane : registration SIT_GET_PS_REG_STATE, operateur, signal.
4. Voix/SMS = IPC baseband Apple (CommCenter) : couche de traduction a ecrire (RE kernelcache iPhone, IPSW public). Hors 1er milestone.

## Milestone realiste : data 4G/5G

kern.hakios.cellular_registered=1 + operateur + en1 up + DHCP + ping. Voix/SMS ensuite.
