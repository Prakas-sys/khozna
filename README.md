# Khozna Platform Ecosystem

[![Flutter](https://img.shields.io/badge/Flutter-3.19+-02569B?logo=flutter)](https://flutter.dev)
[![React](https://img.shields.io/badge/React-18+-61DAFB?logo=react)](https://react.dev)
[![Supabase](https://img.shields.io/badge/Supabase-Database-3ECF8E?logo=supabase)](https://supabase.com)
[![Cloudinary](https://img.shields.io/badge/Cloudinary-Media-3448C5?logo=cloudinary)](https://cloudinary.com)
[![Firebase](https://img.shields.io/badge/Firebase-FCM%20%26%20Analytics-FFCA28?logo=firebase)](https://firebase.google.com)

**Khozna** is a multi-platform real estate & financial application ecosystem featuring a cross-platform mobile application, an administrative web portal, a Supabase backend, Cloudinary media CDN, Firebase notifications & analytics, and AI tool integrations.

---

## Workspace Structure

| Path | Tech Stack / Cloud Service | Purpose |
| :--- | :--- | :--- |
| **`lib/`** | Flutter / Dart | Mobile & Web application for end users. |
| **`admin_dashboard_web/`** | React / Vite / TS | Administrative dashboard portal. |
| **`supabase/`** | PostgreSQL / Deno | Backend database migrations & Edge Functions. |
| **Cloudinary** | Cloud CDN | Image & video hosting, compression, and transformations. |
| **Firebase** | FCM, Analytics, Crashlytics | Real-time push notifications, telemetry, and crash tracking. |
| **`khozna-mcp/`** | Node.js | Model Context Protocol AI server. |
| **`docs/`** | Markdown | Complete project & developer documentation. |

---

## Documentation Index

All detailed project documentation is organized under the [`docs/`](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/README.md) directory:

- 📋 **[Product Requirements Document (PRD)](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/PRD.md)**
- 📖 **[Documentation Hub](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/README.md)**
- 📁 **[Project Structure Guide](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/PROJECT_STRUCTURE.md)**
- 🏗️ **[System Architecture (Supabase, Cloudinary, Firebase)](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/ARCHITECTURE.md)**
- 🚀 **[Developer Setup & Quickstart](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/DEVELOPER_GUIDE.md)**
- 🎨 **[Airbnb UI/UX Design Guidelines](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/DESIGN_GUIDELINES.md)**

---

## Quickstart

```bash
# Run Flutter Mobile App
flutter pub get
flutter run

# Run Admin Web Dashboard
cd admin_dashboard_web
npm install
npm run dev
```

---

*Copyright © Khozna Platform. All rights reserved.*
