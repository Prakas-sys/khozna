# System Architecture & Technical Specifications

This document details the architectural design, tech stack, cloud services, data flow, and integration points of the Khozna platform.

---

## 1. Technology Stack & Cloud Services

| Component | Technology / Service | Purpose & Responsibility |
| :--- | :--- | :--- |
| **Mobile & Web App** | Flutter & Dart | Cross-platform client for iOS, Android, and Web. |
| **Admin Portal** | React, Vite, TypeScript | Web portal for listing management, KYC reviews, and platform metrics. |
| **Backend & Database** | Supabase (PostgreSQL) | Authentication, real-time database, SQL migrations, and RLS security policies. |
| **Cloud Media Storage** | Cloudinary (`cloudinary_flutter`) | High-performance image/video upload, transformations, caching, and CDN delivery. |
| **Push Notifications & Telemetry** | Firebase (FCM, Crashlytics, Analytics) | Push notifications (`firebase_messaging`), crash reporting, and user behavior analytics. |
| **Edge Compute** | Supabase Edge Functions | Deno/TypeScript serverless routines for payment webhooks and async background tasks. |
| **AI Infrastructure** | Model Context Protocol (MCP) | Node.js MCP server (`khozna-mcp`) connecting AI tools with platform APIs. |
| **AI Harness** | ECC Framework (`.agents/`) | Standardized coding rules, skills, and execution workflows. |

---

## 2. High-Level System Data Flow

```
                              ┌───────────────────────────────────┐
                              │     Cloudinary Media CDN          │
                              │ (Video & Image Hosting / Transform│
                              └─────────────────┬─────────────────┘
                                                │
                                                ▼
[ Customer (Mobile/Web App) ] <---> [ Supabase Database & Auth ]
             │                                  ▲
             │                                  │
             ├────────► [ Firebase Services ] ──┤
             │          (Push Notifications,    │
             │           Analytics, Crashlytics)│
             │                                  │
             ▼                                  │
[ Admin (React Web Portal) ] <──────────────────┘
             ▲
             │
[ AI Assistant (Antigravity) ] <---> [ khozna-mcp Server ]
```

---

## 3. Cloud & Third-Party Service Responsibilities

### A. Cloudinary Integration
- **Media Uploads**: Handles property photography, listing reels, avatar images, and KYC documents.
- **Dynamic Optimization**: Serves auto-formatted (WebP/AVIF) and responsive images/videos tailored to device viewports.

### B. Firebase Suite
- **Firebase Messaging (FCM)**: Delivers real-time push notifications for booking alerts, messages, and KYC status updates.
- **Firebase Analytics & Crashlytics**: Provides real-time application stability metrics and usage tracking.

### C. Supabase Core
- **Database & Auth**: PostgreSQL database with Row Level Security (RLS) enforcement.

---

## 4. Architecture Standards

- **Separation of Concerns**: UI screens (`lib/screens`) are decoupled from business logic and data providers (`lib/core/` and `lib/features/`).
- **Row Level Security (RLS)**: Database access is strictly controlled per user/role at the database level via Supabase policies.
- **Vibe-Coding Standards**: All code modifications follow rules defined in `.agents/rules/` to guarantee code quality, performance, and security.
