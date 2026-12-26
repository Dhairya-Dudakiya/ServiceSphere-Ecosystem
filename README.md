<div align="center">

# ServiceSphere 🛠️📍

**Hyperlocal Home Services Marketplace — Connect, Select, and Solve.**

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Backend-Firebase-FFCA28?logo=firebase&logoColor=black)
![Status](https://img.shields.io/badge/Status-Live%20on%20Google%20Play-brightgreen)
![License](https://img.shields.io/badge/License-MIT-purple)

<br />

### 🚀 Download ServiceSphere on Google Play

[![Download Customer App](https://img.shields.io/badge/Google_Play-Customer_App_%E2%80%A2_Live-34A853?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.user)
&nbsp;
[![Download Partner App](https://img.shields.io/badge/Google_Play-Partner_App_%E2%80%A2_Live-34A853?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

</div>

---

> [!IMPORTANT]
> **Live on Google Play Store:** Both the **Customer App** and **Partner (Agent) App** are published and available to download.
> - 📱 **Customer App:** [Download on Google Play](https://play.google.com/store/apps/details?id=com.servicesphere.user)
> - 👷 **Partner / Agent App:** [Download on Google Play](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

**ServiceSphere** is a hyperlocal home services marketplace that bridges customers, local service professionals (Plumbing, Cleaning, Electrical, Painting, Appliance, Carpentry, AC Repair, etc.), and platform administrators in real time. Built with **Flutter** and **Firebase**, it consists of three connected applications (`servicesphere`, `servicesphereagent`, `servicespherehq`) powered by **Cloud Firestore** and **Cloud Functions**.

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

## 📱 Project Overview

- **App Name:** ServiceSphere
- **Domain:** Hyperlocal Marketplace / On-Demand Services
- **Target Region:** Rajkot, Gujarat (Pilot)
- **Current Status:** Published & Live on Google Play Store ([Customer App](https://play.google.com/store/apps/details?id=com.servicesphere.user) · [Partner App](https://play.google.com/store/apps/details?id=com.servicesphere.agent))

### 💡 Ecosystem Architecture
1. **Customer App (`servicesphere`):** Search services, book jobs with map-pin location, compare multiple agent quotes, verify start & completion via 6-digit OTPs, call or chat with assigned pros, pay via Razorpay (Test Mode) or Cash, and browse verified experts.
2. **Partner App (`servicesphereagent`):** Toggle Online/Offline availability, browse a distance-filtered nearby job marketplace, submit competitive quotes, navigate to customer locations, upload work-proof photos, request payment, track profile verification strength, and manage wallet recharges & UPI/bank withdrawals.
3. **Admin Panel (`servicespherehq`):** Real-time **Command Center** with live revenue trajectory (`fl_chart`), PAN/Aadhaar agent KYC approval queue, dynamic category & promo banner management, and atomic agent payout approvals/refunds.

---

## ✨ Key Features

### 👤 Customer Application (`servicesphere`)
- **Dynamic Service Catalog & Search:** Live categories (Plumbing, Cleaning, Electrical, Painting, Appliance, Carpentry, AC Repair) and promotional banners synced from Firestore.
- **Pin-Drop Service Booking:** Enter job details, schedule preferred date/time, and drop a map pin to broadcast requests to nearby pros.
- **Multi-Quote Bidding:** Compare incoming agent quotes and ratings side by side with one-tap **Accept** or **Decline**.
- **Verified Experts Directory:** Filter verified agents by skill/category, inspect reviews, and request directly.
- **Double-OTP Security & Live Comms:** 6-digit Start Code and Completion Code for verified service delivery, plus direct in-app call and chat with the assigned agent.
- **Flexible Payments & Notifications:** **Pay Online** (Razorpay Test Mode) or **Pay with Cash** checkout, dedicated **My Bookings** tabs (Active / Completed / Cancelled), one-tap **Book Again**, and push notification deep linking.

### 👷 Partner Application (`servicesphereagent`)
- **Partner Dashboard & Availability:** Real-time **Online / Offline** toggle, total earnings card, active/completed job counters, rating summary, and live new job opportunities.
- **Nearby Job Marketplace:** Real-time job feed with category filter chips and live distance badges (`geolocator` filtering within `5 km`).
- **Quote Bidding & Navigation:** Inspect scheduled date/time, problem description, and customer address with one-tap map directions before submitting a price quote.
- **Work Proof & Payment Requests:** Direct customer call/chat, after-work proof photo upload, and one-tap **Request Payment** flow.
- **Wallet & Escrow Withdrawals:** Live balance tracking, Razorpay wallet recharge (`Add Money`), transaction history, cash-job commission ledger, and UPI/bank withdrawal requests (`PENDING` / `PAID` / `REJECTED`).
- **Profile Strength & Verification:** Visual profile completion meter and live KYC verification status badge.

### 🛡️ Admin Panel (`servicespherehq`)
- **Live Command Center:** `SYSTEM LIVE` dashboard tracking Total Revenue, Active Jobs, Pending Agents, Total Agents, and an interactive **Revenue Trajectory** chart (`fl_chart`).
- **Agent KYC Verification:** Review submitted PAN Card and Aadhaar Card details with one-tap **Approve** or **Reject** actions.
- **Payouts & Promotions:** Pending + History payout ledger with atomic reject-and-refund transactions, manual wallet recharges, dynamic category builder, and live promo banner editor.

---

## 🛠️ Tech Stack

| Component | Technology |
| :--- | :--- |
| **Frontend** | Flutter (Dart) |
| **Backend** | Firebase (Firestore, Cloud Functions, Firebase Storage) |
| **Auth** | Firebase Auth (Email OTP, Google Sign-In) |
| **Maps & Geo** | `flutter_map` (`latlong2`), `geolocator`, `geocoding` |
| **Payments** | `razorpay_flutter` (Sandbox / Test Mode) + Cash |
| **Charts & Analytics** | `fl_chart` |
| **State & Reactivity** | Real-time Firestore `StreamBuilder`s & `StatefulWidget`s |
| **Notifications** | Firebase Cloud Messaging (`firebase_messaging`, `flutter_local_notifications`) |

---

> “Code is like humor. When you have to explain it, it’s bad.” – Cory House

Thanks for visiting! 🚀
