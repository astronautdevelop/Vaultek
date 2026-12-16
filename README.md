# 🛡️ Vaultek

<p align="center">
  <img src="assets/icons/logo_splash.svg" alt="Vaultek" width="180"/>
</p>

<h3 align="center">La tua cassaforte digitale. Locale. Cifrata. Tua.</h3>

<p align="center">
  <img src="https://img.shields.io/badge/platform-Windows%20%7C%20Android-0078D4?style=for-the-badge&logo=windows&logoColor=white" alt="Platform"/>
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"/>
  <img src="https://img.shields.io/badge/SQLCipher-AES--256-2E7D32?style=for-the-badge&logo=sqlite&logoColor=white" alt="SQLCipher"/>
  <img src="https://img.shields.io/badge/Argon2id-KDF-6A1B9A?style=for-the-badge" alt="Argon2id"/>
  <img src="https://img.shields.io/badge/TOTP-2FA-FF6F00?style=for-the-badge" alt="TOTP"/>
  <img src="https://img.shields.io/badge/status-in%20sviluppo-yellow?style=for-the-badge" alt="Status"/>
</p>

---

## 📖 Indice

- [Descrizione](#-descrizione)
- [Caratteristiche](#-caratteristiche)
- [Architettura di sicurezza](#️-architettura-di-sicurezza)
- [Stack tecnologico](#-stack-tecnologico)
- [Guida per lo sviluppatore](#-guida-per-lo-sviluppatore)
- [Guida per l'utente](#-guida-per-lutente)
- [Struttura del progetto](#-struttura-del-progetto)
- [Roadmap](#️-roadmap)
- [Note e limiti](#️-note-e-limiti)
- [Licenza](#-licenza)

---

## 🎯 Descrizione

**Vaultek** è un gestore di credenziali e archivio personale sicuro che centralizza **password, carte di credito, PIN/PUK e licenze software** in un'unica cassaforte **locale e cifrata**.

Sostituisce la vecchia applicazione Python (tkinter + SQLite in chiaro) con un'architettura **sicura by design**, dove ogni singolo byte sensibile è protetto da cifratura forte e autenticazione a due fattori.

> **Filosofia del progetto**
> - 🔒 **Offline per design** — nessun server, nessun cloud, nessuna telemetria.
> - 🛡️ **Sicuro per costruzione** — cifratura, KDF, 2FA, verifica attiva della chiave.
> - 🖥️ **Desktop-native** — UX curata, System Tray, chiusura in background.
> - 🎨 **Bello da usare** — design Glassmorphism, tema Dark/Light, animazioni fluide.
> - 📱 **Cross-platform** — unica codebase Flutter, Windows-first poi Android.

---

## ✨ Caratteristiche

### 🔐 Sicurezza
- **Cifratura del database** con **SQLCipher (AES-256)** sull'intero file `.db`.
- **Derivazione della chiave** con **Argon2id** (100 MB, 2 iterazioni, 2 parallelismo, 32 byte) e salt persistente.
- **Verifica attiva della chiave** con `PRAGMA cipher_version` + `SELECT count(*) FROM sqlite_master`: una password errata fallisce immediatamente.
- **Secondo fattore obbligatorio** (TOTP, RFC 6238) compatibile con Google Authenticator, Microsoft Authenticator e Authy.
- **Codici di recupero monouso** hashati e salvati in `flutter_secure_storage` (Credential Manager su Windows, Keystore su Android) — mai nel database.
- **Auto-lock** su inattività configurabile.
- **Nessun dato sensibile in chiaro** su disco.

### 🗂️ Gestione contenuti
- **Password** — con email, username, URL, note.
- **Carte di credito** — numero, titolare, scadenza, CVV, note.
- **PIN/PUK** — codici di sblocco per SIM, bancomat, casseforti.
- **Licenze software** — locandina, seriale, data di acquisto, data di scadenza.
- **Immagini manuali** — caricate dall'utente, mai scaricate dal web.
- **Ricerca e filtri** per tipo e testo.

### 🎨 Esperienza utente
- Design **Glassmorphism** con vetro sfocato, bordi chiari e ombre soft.
- **Doppio tema Dark/Light** curato (non una semplice inversione).
- **Palette di sfondi** selezionabile in dark mode.
- **Sfondo animato** con griglia flick in due `RepaintBoundary`.
- **Hover scale** sulle card, **Container Queries**, **Smart Widths**.
- **Glitch RGB** event-driven su momenti chiave (unlock, errore, salvataggio).
- **System Tray** stile Steam con chiusura in background.
- **Auto-lock** su inattività con reset su qualsiasi input.

### 🖥️ Desktop-native (Windows-first)
- Finestra 1100×720 (minimo 420×560), centrata, con titolo e icona dedicati.
- **Chiusura in background** con `setPreventClose(true)` — l'app resta nel tray.
- **Multi-istanza protetta**, tray persistente, menu contestuale.
- **Gestione delle preferenze UI** con `ValueNotifier` (nessun provider/bloc esterno).

---

## 🛡️ Architettura di sicurezza

```mermaid
flowchart TD
    MP["Master Password"] --> ARG["Argon2id KDF<br/>100 MB · 2 iterazioni<br/>parallelismo 2 · 32 byte"]
    ARG --> KEY["Chiave di cifratura<br/>base64, 32 byte"]
    KEY --> SQL["SQLCipher AES-256<br/>su vaultek.db"]
    SQL --> VER["PRAGMA cipher_version<br/>+ SELECT count(*) FROM sqlite_master"]
    VER --> OK{"Chiave valida?"}
    OK -- Sì --> ACC["Accesso al database"]
    OK -- No --> FAIL["Unlock fallito"]
```

**Flusso di unlock:**

1. L'utente inserisce la **Master Password**.
2. Il **salt** viene letto (o creato al primo avvio) da `vaultek_salt.bin`.
3. **Argon2id** deriva la chiave a 32 byte.
4. La chiave viene passata a **SQLCipher** tramite `PRAGMA key`.
5. `PRAGMA cipher_version` verifica che SQLCipher sia caricato.
6. `SELECT count(*) FROM sqlite_master` verifica attivamente la chiave: se la password è errata, la query fallisce immediatamente.
7. Se il **TOTP** è abilitato, viene richiesto il codice a 6 cifre.
8. Solo dopo la doppia verifica l'app accede al database.

**Cosa NON viene mai salvato in chiaro:**

| Dato | Dove vive |
|------|-----------|
| Master Password | Mai, da nessuna parte |
| Chiave derivata | Solo in memoria durante la sessione |
| Segreto TOTP | `flutter_secure_storage` (cifrato dall'OS) |
| Codici di recupero | `flutter_secure_storage` (hashati) |

**Cosa viene salvato in chiaro (metadati non sensibili):**
- `profile.json` — `displayName` e `avatarPath`, solo per la UI di unlock.
- `vaultek_salt.bin` — salt casuale a 16 byte, non è un segreto.

---

## 🧰 Stack tecnologico

| Categoria | Tecnologia |
|-----------|-----------|
| **Linguaggio** | Dart 3 · Flutter 3.x |
| **UI** | Material 3 · Glassmorphism custom |
| **Database** | SQLite + **SQLCipher** (AES-256) via `sqflite_common_ffi` |
| **KDF** | **Argon2id** via `cryptography` |
| **2FA** | **TOTP** (RFC 6238) via `otp` |
| **Storage sicuro** | `flutter_secure_storage` (Credential Manager / Keystore) |
| **Preferenze** | `shared_preferences` |
| **Sistema** | `window_manager`, `tray_manager`, `path_provider`, `file_picker` |
| **QR** | `qr_flutter` |
| **Icone** | `flutter_svg`, `cupertino_icons` |
| **Utility** | `intl`, `crypto`, `path` |

---

## 🚀 Guida per lo sviluppatore

### Prerequisiti

- **Flutter SDK** ≥ 3.x ([installazione](https://docs.flutter.dev/get-started/install))
- **Windows**: Visual Studio 2022 con workload *Desktop development with C++*
- **Android** (per il porting futuro): Android Studio + SDK
- **Git**

### 1. Clona il repository
git clone https://github.com/<tuo-utente>/vaultek.git
cd vaultek

### 2. Installa le dipendenze
```bash
flutter pub get
```
### 3. Avvia in modalità sviluppo
Windows (target principale)
```bash
flutter run -d windows
```
# Android (fase futura)
```bash
flutter run -d android
```
# Lista dei dispositivi disponibili
flutter devices

### 4. Test
```bash
flutter test
```
### 5. Build di release
# Windows
flutter build windows

# Android (APK)
```bash
flutter build apk --release
```
# Android (App Bundle)
```bash
flutter build appbundle --release
```
---

Nota su SQLCipher — il pacchetto sqlite3 + sqflite_common_ffi usa una build di SQLite con SQLCipher integrato. 
Se modifichi la configurazione nativa, verifica che PRAGMA cipher_version restituisca una versione non vuota, 
altrimenti il DatabaseService blocca l'apertura del DB.

---

## `📁 Struttura del codice`

```markdown
## 📁 Struttura del codice

```text
lib/
├── main.dart                       Entry point, window setup, tray, auto-lock
├── models/
│   └── vault_item.dart             Modello con toMap/fromMap
├── screens/
│   ├── splash_screen.dart          Avvio e routing iniziale
│   ├── unlock_screen.dart          Master Password + TOTP
│   ├── dashboard_screen.dart       Griglia elementi
│   ├── add_edit_item_screen.dart   Creazione/modifica elemento
│   ├── item_detail_screen.dart     Dettaglio elemento
│   └── settings_screen.dart        Tema, sfondo, sicurezza, export
├── services/
│   ├── security_service.dart       Argon2id + salt
│   ├── database_service.dart       SQLCipher + verifica chiave
│   ├── vault_service.dart          CRUD su VaultItem
│   ├── totp_service.dart           TOTP + recovery codes
│   ├── auto_lock_service.dart      Timer inattività
│   ├── settings_service.dart       Preferenze UI
│   ├── tray_service.dart           System Tray (Windows)
│   ├── profile_service.dart        Metadati profilo
│   └── paths_service.dart          Path app, salt, DB, immagini
├── theme/
│   └── vaultek_colors.dart         Palette, gradienti, contesto colori
└── widgets/
    ├── app_background.dart         Sfondo animato + palette
    ├── glass_card.dart             Card Glassmorphism
    ├── hover_scale.dart            Hover desktop
    ├── glitch_effect.dart          Glitch RGB event-driven
    ├── secret_field.dart           Campo con reveal
    ├── item_actions_sheet.dart     Menu contestuale elemento
    ├── vault_item_card.dart        Card nella griglia
    └── app_logo.dart               Logo animato
```
---

### 7. Convenzioni del progetto
- Nomi file in snake_case, classi in PascalCase, variabili in camelCase.
- Service layer separato dalla UI — nessuna logica di sicurezza nelle schermate.
- Stato locale con ValueNotifier (niente provider/bloc/altri state manager).
- DB locale offline — nessuna chiamata di rete in nessun punto.
- Commenti in italiano per coerenza con il resto del codice.
- Nessuna nuova dipendenza senza giustificazione esplicita.
- VaultItem con toMap/fromMap per la serializzazione.

---

### 8. Flusso di sviluppo consigliato
1.Completa Windows prima di aprire il porting mobile — evita di rifare UI e sicurezza due volte.
2.Testa sempre password corretta e password errata al primo avvio.
3.Dopo ogni modifica al DB, verifica che PRAGMA cipher_version restituisca un valore valido.
4.Non committare mai vaultek.db, vaultek_salt.bin, profile.json o file .env.
5.Usa il .gitignore fornito per escludere build artifacts e file IDE.

---

### 9. Branches
| Ramo | Contenuto |
|-----------|-----------|
| main | Codice sorgente (questo repo) |
| release | Installer Windows + versione portable |

---

### 👤 Guida per l'utente
Primo avvio
1. Avvia Vaultek — comparirà la schermata di benvenuto.
2. Crea la Master Password — scegli una password lunga e unica. È l'unica chiave per la tua cassaforte: se la perdi, i dati sono irrecuperabili.
3. Configura il TOTP (consigliato, obbligatorio in fase di setup):
   - Scansiona il QR con Google Authenticator, Microsoft Authenticator o Authy.
   - Inserisci il codice a 6 cifre per confermare.
   - Salva i codici di recupero in un luogo sicuro: sono l'unico modo per accedere se perdi l'authenticator.
4. Accedi — d'ora in poi ti basteranno Master Password + codice TOTP.

### Aggiungere un elemento
1. Dalla dashboard, tocca + (o il pulsante "Nuovo elemento").
2. Scegli il tipo:
   - 🔑 Password — email, username, password, URL, note.
   - 💳 Carta di credito — numero, titolare, scadenza, CVV.
   - 🔢 PIN/PUK — codice, descrizione.
   - 💿 Licenza software — locandina (immagine), seriale, data di acquisto, data di scadenza.

3. Compila i campi e salva.
4. L'elemento apparirà nella griglia della dashboard.
   

### Consultare un elemento
- Click su una card per aprire il dettaglio.
- I campi sensibili sono mascherati di default; usa l'icona 👁️ per rivelarli.
- Puoi copiare un campo negli appunti con un tap.
-Puoi modificare o eliminare dal dettaglio o dal menu contestuale.


### Blocco e sblocco
- L'app si blocca automaticamente dopo N minuti di inattività (configurabile in Impostazioni).
- Puoi bloccare manualmente dal menu del tray o dalla dashboard.
- Alla chiusura della finestra, l'app resta nel tray (stile Steam) — non si chiude davvero.
- Per uscire completamente, usa "Esci" dal menu del tray.

---

### Impostazioni
Apri Impostazioni dalla dashboard per:

| Sezione | Cosa puoi fare |
|-----------|-----------|
| Aspetto | Sfondo animato on/off · Tema Dark/Light · Palette di sfondo (solo in dark, con sfondo animato spento) |
| Sicurezza | Attiva/disattiva TOTP · Imposta il blocco automatico (Mai, 1, 5, 10, 15, 30 min) | 
| Dati | Esporta l'intero archivio in un file di testo in chiaro |

⚠️ Attenzione all'export — il file generato contiene tutte le credenziali in chiaro. Conservalo in un luogo sicuro, non condividerlo, non lasciarlo su un dispositivo condiviso.

---

### Backup e trasferimento
- Export → genera un file .txt con tutti gli elementi (in chiaro).
- Import da un altro dispositivo → disponibile in una fase successiva.
- Il database cifrato (vaultek.db) e il salt (vaultek_salt.bin) si trovano nella cartella di supporto dell'app:
  _Windows: %APPDATA%\com.example\vaultek\
  _Android: directory privata dell'app
- Copia entrambi i file per un backup completo e cifrato.
  
---

### Struttura del progetto

| vaultek/ |  |
|-----------|-----------|
| ├── lib/ | # Codice Dart (UI + servizi) |
| ├── assets/ |
│   └── icons/ | # Logo, icona tray |
| ├── windows/ | # Runner Windows (C++) |
| ├── android/ | # Runner Android (Kotlin) |
| ├── ios/ | # Runner iOS (Swift) |
| ├── macos/ | # Runner macOS (Swift) |
| ├── linux/ | # Runner Linux (C++) |
| ├── web/ | # Runner Web |
| ├── pubspec.yaml | # Dipendenze e configurazione |
| └── README.md | # Questo file |

---

### 🗺️ Roadmap
- ☑ Fase 1 — Architettura di sicurezza (Argon2id, SQLCipher, TOTP).
- ☑ Fase 2 — CRUD VaultItem + categorie.
- ☑ Fase 3 — UI Glassmorphism, temi, sfondi animati.
- ☑ Fase 4 — System Tray, auto-lock, chiusura in background (Windows).
- ☑ Fase 5 — Export archivio, impostazioni complete.
- □ Fase 6 — Import da un altro dispositivo.
- □ Fase 7 — Porting Android (Keystore, layout responsive, gestione back).
- □ Fase 8 — Backup automatico cifrato opzionale.
- □ Fase 9 — Auto-compilazione credenziali (estensione browser).

---

### ⚠️ Note e limiti
- Offline per design — nessuna sincronizzazione cloud, nessun server, nessuna telemetria.
- Immagini manuali — le locandine dei software vanno caricate dall'utente; nessun download dal web.
- Master Password irrecuperabile — se la perdi, i dati sono persi. Non esiste un meccanismo di recovery (by design).
- Windows-first — il porting Android è in roadmap e segue le fasi Windows.
- Export in chiaro — l'export è intenzionalmente in chiaro (per portabilità), ma va protetto manualmente.
- SQLCipher obbligatorio — l'app rifiuta di aprire il DB se SQLCipher non è caricato.
  
---

### 📜 Licenza
Progetto privato. Tutti i diritti riservati.
<p align="center"> <sub>Costruito con ❤️ e ☕ — <strong>Vaultek</strong> · 2026</sub> </p> ```
