# PFE University Platform — Portal Design System

This document is the **official visual reference** for all external-facing Experience Cloud (LWR) portals on the PFE University Platform (Teacher Portal, Responsible views, and future Student Portal). All values below are extracted directly from the established **My Profile** implementation ([`profileDesignTokens.css`](force-app/main/default/lwc/profileDesignTokens/profileDesignTokens.css), [`responsibleProfile.css`](force-app/main/default/lwc/responsibleProfile/responsibleProfile.css), and [`profilePhotoUpload.css`](force-app/main/default/lwc/profilePhotoUpload/profilePhotoUpload.css)).

---

## 1. Color Palette

| Token | Hex / Value | Usage |
|---|---|---|
| `--mp-primary` | `#172554` | Deep university navy — primary buttons, page title, active brand accents, overview top border |
| `--mp-secondary` | `#334155` | Slate dark — secondary badges, subtle UI chrome |
| `--mp-accent` | `#3B82F6` | Platform blue — active navigation highlight, card header icons, info field icons |
| `--mp-accent-soft` | `#EFF6FF` | Soft blue tint — active sidebar item background, avatar placeholder background |
| `--mp-bg` | `#F8FAFC` | Main page & field item background |
| `--mp-card-bg` | `#FFFFFF` | Card, header, and sidebar surface background |
| `--mp-text-main` | `#0F172A` | Primary headings and field values |
| `--mp-text-secondary` | `#64748B` | Subtitles, uppercase field labels, inactive nav text, hints, notices |
| `--mp-border` | `#E2E8F0` | Card borders, header/sidebar dividers, avatar ring |
| `--mp-border-subtle` | `#F1F5F9` | Card header bottom divider, info item borders, read-only pill background |
| `--mp-success` | `#16A34A` | Success states & toast feedback |
| `--mp-success-soft` | `#F0FDF4` | Success container background |
| `--mp-error` | `#DC2626` | Error states, destructive/remove photo actions, logout hover accent |
| `--mp-error-soft` | `#FEF2F2` | Error banner & destructive button hover background |
| `--mp-warning` | `#D97706` | Warning icon & status accent |
| `--mp-warning-soft` | `#FFFBEB` | Warning banner background |

---

## 2. Typography

- **Font Family**: `-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif`
- **Scale**:
  - **Page Title (`h1`)**: `26px`, weight `700`, line-height `1.2`, letter-spacing `-0.02em`, color `#172554` (`22px` on mobile `<= 480px`)
  - **Profile / Hero Name (`h2`)**: `22px`, weight `700`, line-height `1.25`, letter-spacing `-0.01em`, color `#0F172A`
  - **Card Title (`h2`)**: `16px`, weight `600`, letter-spacing `-0.01em`, color `#0F172A`
  - **Body / Field Value**: `14px–15px`, weight `500` (values) / `400` (descriptions), line-height `1.45–1.5`, color `#0F172A` / `#64748B`
  - **Navigation Item Label**: `14px`, weight `500` (inactive) / `600` (active)
  - **Field Label (Uppercase)**: `11px`, weight `600`, `text-transform: uppercase`, letter-spacing `0.05em`, color `#64748B`
  - **Badges / Pills**: `11px–12px`, weight `600`

---

## 3. Spacing & Layout

- **Page Padding**: `32px 24px 56px` on desktop; `20px 14px 40px` on tablet/mobile (`<= 768px`)
- **Max Content Container**: `1040px` centered, `24px` vertical gap between cards
- **Card Header Padding**: `18px 24px` (`16px 18px` on `<= 768px`)
- **Card Body Padding**: `24px` (`18px` on `<= 768px`)
- **Portal Shell Dimensions**:
  - **Header Height**: `64px` (sticky top, full-width, `1px solid #E2E8F0` bottom border)
  - **Sidebar Width (Desktop)**: `260px` (`228px` on tablet `769px–1024px`)
  - **Mobile Drawer Breakpoint**: `<= 768px` (collapsible off-canvas drawer with backdrop)

---

## 4. Border Radius & Elevation

- **Large Radius (`--mp-radius-lg`)**: `16px` (cards)
- **Medium Radius (`--mp-radius-md`)**: `12px` (icon containers, warning banners)
- **Small Radius (`--mp-radius-sm`)**: `8px` (buttons, info items, sidebar nav items, notices)
- **Pill / Avatar Radius**: `9999px` / `50%`
- **Shadows**:
  - `--mp-shadow-sm`: `0 1px 2px rgba(15, 23, 42, 0.04), 0 1px 3px rgba(15, 23, 42, 0.06)`
  - `--mp-shadow-md`: `0 4px 14px rgba(15, 23, 42, 0.06)`
- **Transition**: `0.2s cubic-bezier(0.4, 0, 0.2, 1)`

---

## 5. Buttons, Icons & Navigation States

- **Primary Button**: Background `#172554`, text `#FFFFFF`, border `1px solid #172554`, radius `8px`, padding `7px 14px`, hover `#1E3A8A`
- **Danger / Outline Button**: Background `#FFFFFF`, text `#DC2626`, border `1px solid #FECACA`, hover `#FEF2F2`
- **Icons**: Standard Salesforce SLDS `lightning-icon` (`xx-small` in nav/labels/badges, `x-small` in card headers, `small` in header actions)
- **Sidebar Navigation States**:
  - **Inactive**: Transparent background, text `#334155`, icon `#64748B`
  - **Hover**: Background `#F1F5F9`, text `#0F172A`, icon `#172554`
  - **Active**: Background `#EFF6FF` (`--mp-accent-soft`), text `#172554` (`font-weight: 600`), icon `#3B82F6` (`--mp-accent`), subtle left accent bar (`3px solid #3B82F6`)
- **Logout Action**: Visually separated at the bottom of the sidebar (`border-top: 1px solid #E2E8F0`), neutral text `#64748B`, hover `#FEF2F2` background with `#DC2626` text/icon.

---

## 6. Official Platform Logo

- **Source Asset**: [`img/logo.jpeg`](img/logo.jpeg) (`2528 x 1696` JPEG)
- **Salesforce Static Resource**: `portalLogo` (`force-app/main/default/staticresources/portalLogo.jpeg`)
- **Header Usage**: Imported via `@salesforce/resourceUrl/portalLogo`, rendered at `36px` height with `width: auto` and `object-fit: contain`.
