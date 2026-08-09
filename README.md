# Shortly

**Short links. Smarter sharing.**

A secure and modern URL shortener built with Flutter, Supabase, Firebase Hosting, and Cloudflare Turnstile.

🌐 **Live:** [tryshortly.pro](https://tryshortly.pro)

<p align="center">
  <img src="docs/screenshots/home.png" alt="Shortly Home Page" width="700">
</p>

## ✨ Features

- Create short, shareable URLs
- Password-protected links
- Link expiration
- Click limits
- Click tracking and link history
- Link management
- Cloudflare Turnstile bot protection
- Abuse prevention and rate limiting
- Privacy, Terms, Report Abuse, and About pages

## ⚙️ Advanced Link Controls

<p align="center">
  <img src="docs/screenshots/advanced-settings.png" alt="Shortly Advanced Settings" width="650">
</p>

Shortly allows users to optionally configure:

- **Password Protection** — require a password before redirecting.
- **Link Expiration** — automatically disable a link at a chosen time.
- **Click Limit** — stop redirecting after a maximum number of visits.

## 🛡️ Trust & Responsible Use

<p align="center">
  <img src="docs/screenshots/about.png" alt="About Shortly" width="600">
</p>

Shortly includes dedicated pages for About, Privacy, Terms & Acceptable Use, Report Abuse, and Help & Support.
## 🧰 Tech Stack

### Frontend
- Flutter
- Dart
- Google Fonts

### Backend
- Supabase
- PostgreSQL
- Supabase Edge Functions
- Deno

### Hosting & Security
- Firebase Hosting
- Cloudflare Turnstile

---

## 🏗️ How It Works

```text
User
  │
  ▼
Flutter Web
  │
  ├── Create / Manage Links
  │        │
  │        ▼
  │   Supabase Edge Functions
  │        │
  │        ▼
  │     PostgreSQL
  │
  ▼
tryshortly.pro/<short-code>
  │
  ▼
Firebase Hosting
  │
  ▼
Supabase Resolver
  │
  ▼
Destination URL
```

Short codes use a canonical 12-character alphanumeric format.

---

## 🚀 Getting Started

### Prerequisites

Make sure you have installed:

- Flutter
- Node.js
- Firebase CLI
- Supabase CLI

### Clone the repository

```bash
git clone https://github.com/YOUR_USERNAME/shortly-url-shortener.git
cd shortly-url-shortener
```

### Install Flutter dependencies

```bash
flutter pub get
```

### Install Node dependencies

```bash
npm install
```

### Environment configuration

Create a `.env` file based on:

```text
.env.example
```

Fill in your own public project configuration.

Never commit `.env` or private secret values.

### Run locally

```bash
flutter run -d chrome --dart-define-from-file=.env
```

### Build for Web

```bash
flutter build web --release --dart-define-from-file=.env
```

---

## 🧪 Testing

Run Flutter tests:

```bash
flutter test
```

Run static analysis:

```bash
flutter analyze
```

The project also includes focused tests for routing, short-code validation, password flows, security controls, and backend behavior.

---

## 📁 Project Structure

```text
lib/
├── controllers/
├── models/
├── repositories/
├── screens/
├── services/
├── utils/
└── widgets/

supabase/
├── functions/
├── migrations/
└── tests/

test/
web/
tool/
```

---

## 🌐 Public Pages

Shortly includes dedicated pages for:

- About
- Help & Support
- Privacy Policy
- Terms & Acceptable Use
- Report Abuse

The production site also provides `robots.txt` and `sitemap.xml`.

---

## ⚠️ Acceptable Use

Shortly must not be used for phishing, malware distribution, credential theft, fraud, spam, deceptive impersonation, or other malicious activity.

Suspicious Shortly links can be reported through the **Report Abuse** page on the website.

---

## 👩‍💻 Author

Made by **Layan**

X: [@layanitt](https://x.com/layanitt)

---

## 🔗 Live Website

### [tryshortly.pro](https://tryshortly.pro)