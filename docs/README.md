# Khozna Platform Ecosystem

Welcome to the official developer documentation for the **Khozna** platform ecosystem.

This directory (`docs/`) serves as the single source of truth for the project's product specifications, architecture, directory organization, backend infrastructure, AI guardrails, and UI/UX design standards.

---

## Documentation Index

| Document | Description |
| :--- | :--- |
| **[Product Requirements Document (PRD)](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/PRD.md)** | Product vision, target personas, core feature matrix, and data entities. |
| **[Project Structure Guide](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/PROJECT_STRUCTURE.md)** | Detailed breakdown of every folder and file in this repository. |
| **[Architecture Overview](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/ARCHITECTURE.md)** | Technical design, system components, tech stack, Cloudinary, Firebase & Supabase. |
| **[Developer Guide & Setup](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/DEVELOPER_GUIDE.md)** | Step-by-step instructions to run the Flutter mobile app, Web Dashboard, and backend services. |
| **[AI Guardrails & Permissions](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/AI_GUARDRAILS.md)** | Safety rules preventing AI agents from touching unapproved files or permissions. |
| **[Airbnb UI/UX Design Guidelines](file:///d:/STARTUP/Khozna/KHOZNA.COM/docs/DESIGN_GUIDELINES.md)** | Clean, subtle, Airbnb-inspired design principles, shadows, and button micro-interactions. |

---

## Quick Repository Map

- **`lib/`**: Flutter Mobile App (Dart) — Core features, screens, widgets, and services.
- **`admin_dashboard_web/`**: Admin Web Dashboard (Vite + React + TypeScript).
- **`supabase/`**: Database migrations & edge functions.
- **`khozna-mcp/`**: Model Context Protocol (MCP) server for AI integrations.
- **`.agents/`**: AI Agent System (rules, skills, and execution workflows).
- **`docs/`**: Complete system documentation hub.
