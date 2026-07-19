# abevjava-docker

Tudjuk mennyire makacs tud lenni az abevjava ÁNYK szoftver, ha nem Windows-on futtatjuk, ezért létrehoztunk egy megoldást, hogy nektek ezzel többé **ne kelljen** foglalkozni. Vegyétek, vigyétek, friss ropogós! 
Működik minden olyan rendszeren, ami képes dockert futtatni.

---

## Indítás

```bash
git clone https://github.com/hexa-security-kft/Abevjava-docker-for-everybody.git abevjava-docker
cd abevjava-docker
docker compose up -d --build          # első build pár perc
```

Két böngésző-cím van (mindkettő **HTTPS**, self-signed cert — az első
megnyitáskor fogadd el egyszer a figyelmeztetést):

| Cím | Mire jó |
|---|---|
| `https://localhost:6081/` | **Feltöltő** — ide dobod a NAV telepítőt |
| `https://localhost:6080/anyk_java.html` | **Maga az ÁNYK** (noVNC) |

## Az ÁNYK telepítése (egyszeri)

A NAV szoftverét **nem tartalmazza** ez a repó (nem rakhatok fel NAV által kiadott szoftvereket),
ezért következő képpen kell hozzáadni:

1. Töltsd le a NAV telepítőt a [nav.gov.hu](https://www.nav.gov.hu) oldaláról
   (Nyomtatványkitöltő programok).

2. A **feltöltő oldalon** (`(https://localhost:6081/)`) válaszd ki a fájlt → **Feltöltés**.
   - `.exe` kiterjesztés - A konténer kicsomagolja és kiszedi belőle az appot.
   - `.jar` kiterjesztés - Közvetlenül elindul.
<center><img width="883" height="315" alt="image" src="https://github.com/user-attachments/assets/043bf20f-16bd-49e2-a7a2-e6b01b03a999" />
</center>

3. Ezek után egyszerűen rákattintasz a feltöltés alatti link-re(https://localhost:6080/anyk_java.html) és máris hozzáférsz a szoftverhez.
<center><img width="1280" height="749" alt="image" src="https://github.com/user-attachments/assets/5ba3b9d5-2945-479a-9c22-c7b77efa0f12" />
</center>

A telepített app + a kitöltött nyomtatványaid a `./data` mappában maradnak, így
**csak egyszer kell** ezt végigcsinálni.


## Jó, ha tudod

- A tanúsítvány **self-signed** → a böngésző egyszer figyelmeztet, fogadd el.
- A felület alapból a **LAN-on is elérhető** (`https://<géped-IP-je>:6080/…`),
  és **nincs rajta jelszó** 

## Adatok, hordozhatóság

- Minden a **`./data`** volume-ban perzisztens (app, nyomtatványok, TLS-cert) —
  a `.gitignore` kizárja, sosem kerül a repóba.
- Másik gépre viheted az egészet: vidd a repót, `docker compose up -d --build`,
  töltsd fel a telepítőt — vagy mentsd az image-et (`docker save`) és töltsd be
  a másik gépen.

## Köszönet / jogi

Ez a projekt csak egy futtatókörnyezetet csomagol a szoftver köré, NAV-szoftvert nem
terjeszt. Köszönjük, ha használjátok!

Üdv:
Hexa Security Kft.
