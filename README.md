<div align="center">

# ServiceSphere 🛠️📍

### *The marketplace for every home service — Connect, select, and solve.*

A hyperlocal, real-time home services ecosystem bridging homeowners, verified local professionals, and platform administrators across **Rajkot, Gujarat**.

<br />

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Functions%20%7C%20FCM-FFCA28?style=flat-square&logo=firebase&logoColor=black)
![Status](https://img.shields.io/badge/Google_Play-Live_in_Production-34A853?style=flat-square&logo=google-play&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-6f42c1?style=flat-square)

<br />

### 🚀 Download on Google Play

[![Download Customer App](https://img.shields.io/badge/Google_Play-Customer_App_%E2%80%A2_Live-34A853?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.user)
&nbsp;&nbsp;
[![Download Partner App](https://img.shields.io/badge/Google_Play-Partner_App_%E2%80%A2_Live-1B5E20?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

<br />

[✨ Why ServiceSphere](#-why-servicesphere) • [🔄 How It Works](#-how-it-works) • [📸 Screenshots](#-app-screenshots) • [🏗️ Ecosystem](#-ecosystem-architecture) • [🛠️ Tech Stack](#-tech-stack) • [🗺️ Roadmap](#-roadmap)

</div>

---

> [!IMPORTANT]
> **Live on Google Play Store:** Both the **Customer App** (`com.servicesphere.user`) and the **Partner / Agent App** (`com.servicesphere.agent`) are published and available to install.
> - 📱 **Need a home service?** [Install ServiceSphere Customer App](https://play.google.com/store/apps/details?id=com.servicesphere.user)
> - 👷 **Are you a technician or service pro?** [Install ServiceSphere Partner App](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

---

## ✨ Why ServiceSphere?

| 🛡️ KYC-Verified Pros | 🏷️ Multi-Quote Bidding | 🔐 Double-OTP Security | 💳 Flexible Checkout |
| :--- | :--- | :--- | :--- |
| Every partner undergoes PAN / Aadhaar verification via the Admin Panel before going live. | Compare competing quotes and ratings from nearby pros instead of paying blind fixed fees. | 6-digit Start & Completion OTPs confirm the right technician arrived and finished the job. | Pay online via Razorpay or settle with cash after reviewing after-work proof photos. |

---

## 🔄 How It Works

    1. Customer posts a job & drops a map pin (Plumbing, Cleaning, Electrical, AC Repair, etc.)
            │
            ▼
    2. Nearby verified partners (within 5 km) receive the live broadcast & submit price quotes
            │
            ▼
    3. Customer compares quotes & ratings ──► Accepts the best pro
            │
            ▼
    4. Partner navigates to location ──► Enters Customer's 6-digit Start OTP to begin work
            │
            ▼
    5. Partner uploads after-work proof photo ──► Customer pays Online (Razorpay) or Cash
            │
            ▼
    6. Admin Command Center tracks live revenue, 10% commission ledger, and UPI/bank payouts

---

## 📸 App Screenshots

### 👤 Customer App (`servicesphere`)
| Home & Categories | Book a Service | Compare Agent Quotes |
| :---: | :---: | :---: |
| <img src="screenshots/customer_home.jpeg" alt="Customer Home Screen" width="220" /> | <img src="screenshots/customer_booking.jpeg" alt="Book a Service Form" width="220" /> | <img src="screenshots/customer_quotes.jpeg" alt="Compare Agent Quotes" width="220" /> |

| Live Start OTP & Chat | Online & Cash Checkout | Job Notifications |
| :---: | :---: | :---: |
| <img src="screenshots/customer_otp.jpeg" alt="Start Code OTP Verification" width="220" /> | <img src="screenshots/customer_payment.jpeg" alt="Pay Online or Cash" width="220" /> | <img src="screenshots/customer_notifications.jpeg" alt="Job Completion Notifications" width="220" /> |

---

### 👷 Partner App (`servicesphereagent`)
| Partner Dashboard | Nearby Job Marketplace | Job Details & Quote |
| :---: | :---: | :---: |
| <img src="screenshots/partner_home.jpeg" alt="Partner Dashboard" width="220" /> | <img src="screenshots/partner_marketplace.jpeg" alt="Nearby Job Marketplace" width="220" /> | <img src="screenshots/partner_job_details.jpeg" alt="Job Details and Quote Price" width="220" /> |

| Work Proof & Payment Request | Wallet & Razorpay Recharge | Profile Strength & KYC |
| :---: | :---: | :---: |
| <img src="screenshots/partner_work_proof.jpeg" alt="Work Proof Upload and Request Payment" width="220" /> | <img src="screenshots/partner_wallet.jpeg" alt="Partner Wallet and Transaction History" width="220" /> | <img src="screenshots/partner_profile.jpeg" alt="Partner Profile Strength" width="220" /> |

---

### 🛡️ Admin Panel (`servicespherehq`)
| Command Center & Revenue Chart | Pending Agent KYC Approvals |
| :---: | :---: |
| <img src="screenshots/admin_dashboard.jpeg" alt="Admin Command Center" width="220" /> | <img src="screenshots/admin_kyc.jpeg" alt="Pending KYC Approvals" width="220" /> |

---

## 🏗️ Ecosystem Architecture

Built as a 3-app **Flutter** and **Firebase** monorepo sharing a real-time **Cloud Firestore** backend and **Cloud Functions** pipeline:

| App Module | Role | Release Status | Core Responsibility |
| :--- | :--- | :--- | :--- |
| **`servicesphere`** | Customer App | 🟢 Live on Play Store | Service search, pin-drop booking, quote comparison, OTP verification, chat/call, payments |
| **`servicesphereagent`** | Partner App | 🟢 Live on Play Store | Online/Offline toggle, 5 km job feed, bidding, navigation, work proof photos, wallet & payouts |
| **`servicespherehq`** | Admin Panel | 🔒 Internal Operations | Live KPI & revenue analytics, PAN/Aadhaar KYC queue, dynamic categories, atomic payouts |

---

## 🚀 Key Features

### 👤 Customer Application (`servicesphere`)
- **Dynamic Service Catalog & Search:** Live categories (Plumbing, Cleaning, Electrical, Painting, Appliance, Carpentry, AC Repair) and promotional banners synced from Firestore.
- **Pin-Drop Service Booking:** Schedule date/time, describe the issue, and drop a map pin to locate nearby pros instantly.
- **Multi-Quote Bidding:** Compare competing agent quotes and ratings side by side with one-tap **Accept** or **Decline**.
- **Verified Experts Directory:** Filter verified pros by skill/category, inspect reviews, and request directly.
- **Double-OTP Security & Direct Comms:** 6-digit Start Code and Completion Code for verified service delivery, plus direct in-app call and chat.
- **Flexible Checkout & History:** Pay Online (Razorpay Test Mode) or Pay with Cash, dedicated **My Bookings** tabs (Active / Completed / Cancelled), one-tap **Book Again**, and push notification deep linking.

### 👷 Partner Application (`servicesphereagent`)
- **Partner Dashboard & Availability:** Real-time **Online / Offline** toggle, total earnings card, active/completed job counters, rating summary, and live opportunities feed.
- **Nearby Job Marketplace:** Distance-filtered real-time job board (`5 km` radius via `geolocator`) with category filter chips and live distance badges.
- **Quote Bidding & Navigation:** Inspect scheduled slot, problem description, and address with one-tap map directions before quoting.
- **Work Proof & Payment Requests:** Direct customer call/chat, after-work completion photo upload, and one-tap **Request Payment** flow.
- **Wallet & Escrow Withdrawals:** Live balance tracking, Razorpay wallet recharge (`Add Money`), transaction history, cash-job commission ledger, and UPI/bank withdrawal requests (`PENDING` / `PAID` / `REJECTED`).
- **Profile Strength & KYC:** Visual profile completion progress bar and live verification status indicator.

### 🛡️ Admin Panel (`servicespherehq`)
- **Live Command Center:** `SYSTEM LIVE` KPI dashboard tracking Total Revenue, Active Jobs, Pending Agents, Total Agents, and an interactive **Revenue Trajectory** chart (`fl_chart`).
- **Agent KYC Verification:** Review submitted PAN Card and Aadhaar Card details with one-tap **Approve** or **Reject** actions.
- **Payouts & Catalog Control:** Pending + History payout ledger with atomic reject-and-refund Firestore transactions, manual wallet recharges, dynamic category builder, and live promo banner editor.

---

## 🛠️ Tech Stack

| Component | Technology |
| :--- | :--- |
| **Frontend** | Flutter (Dart) · Material Design 3 |
| **Backend** | Firebase (Cloud Firestore, Cloud Functions, Firebase Storage) |
| **Authentication** | Firebase Auth (Email OTP, Google Sign-In) |
| **Maps & Geolocation** | `flutter_map` (`latlong2`), `geolocator`, `geocoding` |
| **Payments** | `razorpay_flutter` (Sandbox / Test Mode) + Cash |
| **Charts & Analytics** | `fl_chart` |
| **State & Reactivity** | Real-time Firestore `StreamBuilder`s & `StatefulWidget`s |
| **Notifications** | Firebase Cloud Messaging (`firebase_messaging`, `flutter_local_notifications`) |

---

## 🗺️ Roadmap

Planned UI and growth upgrades to improve customer trust and regional reach:

- [ ] **Customer Home Upgrade:** Top live location selector, promotional offer carousel, and "Popular Services" cards with transparent starting prices
- [ ] **Live Booking Progress Stepper:** Visual timeline (`Requested → Quotes Received → On the Way → Work Started → Completed`)
- [ ] **Enhanced Quote Cards:** Display partner distance, ETA, and completed jobs count on every incoming quote
- [ ] **Regional Language Support:** Gujarati and Hindi UI toggles for customers and local technicians
- [ ] **WhatsApp Referral & Share Flow:** One-tap neighbor invite and verified technician profile sharing

---

## 👨‍💻 Author & Contact

Built by **Dhairya Dudakiya** — Flutter Developer & B.Tech Computer Engineering Graduate.

[![LinkedIn](https://img.shields.io/badge/-LinkedIn-0A66C2?style=flat-square&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/dhairya-dudakiya)
[![GitHub](https://img.shields.io/badge/-GitHub-181717?style=flat-square&logo=github&logoColor=white)](https://github.com/Dhairya-Dudakiya)
[![Email](https://img.shields.io/badge/-Email-EA4335?style=flat-square&logo=gmail&logoColor=white)](mailto:dhairyadudakiya52056@gmail.com)

---

<div align="center">

> *“Code is like humor. When you have to explain it, it’s bad.” – Cory House*

Thanks for visiting! ⭐ Star the repo if you find this project useful.

</div>
