# soc/google/gs201 — Tensor G3

A creer a partir de soc/google/gs101 (Tensor G1) en corrigeant le register map
depuis le device tree stock husky, et en backportant les deltas gs202 -> gs201
connus de LeR33/ios-tegu (Pixel 9a, Tensor G4).

Elements a verifier/adapter : pinctrl (bases alive/far), UFS controller + tables
PHY (shim/ufsphy_tables.h), CMU, GIC, DWC3 USB, Mali-G715 (pas de pilote XNU
natif -> known-limit), wlan (wlan_msgbuf / wlan_seq).

Voir PORTING-HUSKY.md a la racine pour le plan complet.
