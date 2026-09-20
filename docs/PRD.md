# Product Requirements Document (PRD) — Khozna Platform

**Product Name**: Khozna  
**Version**: `1.0.4`  
**Target Platform**: Mobile (iOS & Android via Flutter), Web (Flutter Web & React Admin Dashboard)  
**Core Stack**: Flutter, React/Vite, Supabase (PostgreSQL & Edge Functions), Cloudinary, Firebase (FCM)

---

## 1. Executive Summary & Product Vision

**Khozna** is a modern, next-generation real estate and property rental ecosystem designed for high visual engagement and seamless booking experiences. Combining interactive property reels (short video tours), instant booking workflows, strict KYC verification, and Airbnb-inspired UI/UX, Khozna simplifies property discovery and rental management.

---

## 2. Target Audience & Personas

1. **Property Seekers / Guests**: Users browsing properties, watching video reels, making bookings, and communicating with owners.
2. **Property Owners / Hosts**: Hosts listing properties, uploading media reels, managing reservations, and completing KYC verification.
3. **Platform Administrators**: Superusers managing listings, reviewing KYC documents, monitoring platform analytics, and configuring system parameters via the Web Admin Dashboard.

---

## 3. Core Feature Matrix

### A. Mobile Application (`lib/`)
- 🎥 **Property Reels**: Video-based property tours with continuous playback, smooth overlays, and direct booking CTA pills.
- 🔍 **Interactive Search & Discovery**: Map-based cluster view (`flutter_map`), search filters (location, price, amenities), and category cards.
- 📅 **Booking & Reservation Engine**: Date picker, pricing calculation (formatted with Nepalese Rupee SVG), reservation request flow, and confirmation receipts.
- 🪪 **Mandatory KYC Verification**: Owner identity verification flow requiring photo ID and location verification for data security.
- 🔔 **Real-Time Notification System**: Airbnb-style toast alerts and Firebase Cloud Messaging (FCM) push notifications.
- 🔐 **Authentication & Security**: Supabase Auth (Email, Google Sign-In), Secure Storage (`flutter_secure_storage`), and compromised device checks.

### B. Admin Web Portal (`admin_dashboard_web/`)
- 📊 **Analytics Dashboard**: Overview of active listings, total bookings, platform revenue, and new user signups.
- 📋 **Listing & Verification Queue**: Approve/reject property listings and verify host KYC submissions.
- 👤 **User & Role Management**: Administrative user permissions and role controls.

### C. Backend & Cloud Infrastructure (`supabase/`, Cloudinary, Firebase)
- 🗄️ **Supabase PostgreSQL**: Relational schema with strict Row Level Security (RLS) policies.
- ☁️ **Cloudinary CDN**: High-speed image optimization and compressed video reel streaming (`cloudinary_flutter`).
- 📲 **Firebase Suite**: FCM push notifications, Crashlytics stability monitoring, and analytics.

---

## 4. Key Data Entities

| Entity | Core Attributes |
| :--- | :--- |
| **Users / Profiles** | `id`, `email`, `full_name`, `avatar_url`, `phone`, `kyc_status`, `role`, `created_at` |
| **Properties** | `id`, `owner_id`, `title`, `description`, `price_per_night`, `location`, `latitude`, `longitude`, `amenities`, `images`, `status` |
| **Reels** | `id`, `property_id`, `video_url`, `thumbnail_url`, `caption`, `likes_count`, `created_at` |
| **Bookings** | `id`, `property_id`, `guest_id`, `check_in`, `check_out`, `total_price`, `status`, `created_at` |
| **KYC Verification** | `id`, `user_id`, `id_document_url`, `verified_location`, `status`, `submitted_at` |

---

## 5. Non-Functional Requirements & Vibe-Coding Standards

- 🎨 **Airbnb UI/UX Aesthetic**: Soft diffuse shadows (`Black12`), pill buttons (`BorderRadius.circular(50)`), clean whitespace, and subtle micro-animations (150ms transition).
- 🚀 **Performance**: Rapid page load times with lazy-loaded network images (`cached_network_image`) and compressed video reels (`video_compress`).
- 🛡️ **Security**: Zero hardcoded credentials (all loaded dynamically via `.env`), strict null-safety, and linter conformance (`flutter analyze`).
