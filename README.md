<div align="center">

# ServiceSphere 🛠️📍

**Hyperlocal Home Services Marketplace — Connect, Select, and Solve.**

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Backend-Firebase-FFCA28?logo=firebase&logoColor=black)
![Status](https://img.shields.io/badge/Status-Live%20on%20Google%20Play-brightgreen)
![License](https://img.shields.io/badge/License-MIT-purple)

<br />

### 🚀 Try ServiceSphere on Google Play

[![Download Customer App](https://img.shields.io/badge/Google_Play-Customer_App_%E2%80%A2_Live-34A853?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.user)
&nbsp;
[![Download Partner App](https://img.shields.io/badge/Google_Play-Partner_App_%E2%80%A2_Alpha-414141?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

</div>

---

> [!IMPORTANT]
> **Live Production Release:** The **Customer App** is live on the Google Play Store, and the **Partner (Agent) App** is live in Closed Alpha testing.
> - 📱 **Customer App:** [Download on Google Play](https://play.google.com/store/apps/details?id=com.servicesphere.user)
> - 👷 **Partner / Agent App:** [Open on Google Play](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

**ServiceSphere** is a hyperlocal home services marketplace that bridges customers, local service professionals (Electricians, Plumbers, Cleaners, etc.), and platform administrators in real time. Built with **Flutter** and **Firebase**, it consists of three connected applications (`servicesphere`, `servicesphereagent`, `servicespherehq`) powered by **Cloud Firestore** and **Cloud Functions**.

---

## 📸 App Screenshots

### 👤 Customer App (`servicesphere`)
| Home & Categories | Multi-Quote Bidding | Booking & Double-OTP | Payments & History |
| :---: | :---: | :---: | :---: |
| <img src="screenshots/customer_home.png" alt="Customer Home Screen" width="200" /> | <img src="screenshots/customer_quotes.png" alt="Multi-Quote Comparison" width="200" /> | <img src="screenshots/customer_otp.png" alt="Double OTP Verification" width="200" /> | <img src="screenshots/customer_bookings.png" alt="My Bookings Screen" width="200" /> |

### 👷 Partner App (`servicesphereagent`)
| Nearby Job Feed | Submit Quote | Work Proof & OTP | Wallet & Withdrawals |
| :---: | :---: | :---: | :---: |
| <img src="screenshots/agent_feed.png" alt="Nearby Job Feed" width="200" /> | <img src="screenshots/agent_quote.png" alt="Quote Bidding Screen" width="200" /> | <img src="screenshots/agent_proof.png" alt="Work Proof Upload" width="200" /> | <img src="screenshots/agent_wallet.png" alt="Agent Wallet & Payouts" width="200" /> |

### 🛡️ Admin Panel (`servicespherehq`)
| Live KPI & Revenue Dashboard | KYC & Payout Approvals |
| :---: | :---: |
| <img src="screenshots/admin_dashboard.png" alt="Admin Revenue Dashboard" width="380" /> | <img src="screenshots/admin_payouts.png" alt="KYC and Payout Management" width="380" /> |

---

## 📱 Project Overview

- **App Name:** ServiceSphere
- **Domain:** Hyperlocal Marketplace / On-Demand Services
- **Target Region:** Rajkot, Gujarat (Pilot)
- **Current Status:** Live on Google Play Store ([Customer App](https://play.google.com/store/apps/details?id=com.servicesphere.user)) · Closed Alpha ([Partner App](https://play.google.com/store/apps/details?id=com.servicesphere.agent))

### 💡 Ecosystem Architecture
1. **Customer App (`servicesphere`):** Book services, compare multiple agent quotes, verify start & completion via 6-digit OTPs, pay via Razorpay (Test Mode) or Cash, chat, rate, and browse verified experts.
2. **Partner App (`servicesphereagent`):** Nearby broadcast job feed (`geolocator` distance filtering), multi-quote bidding, before/after work proof photos, double-OTP verification, in-app wallet, and UPI/bank withdrawal requests.
3. **Admin Panel (`servicespherehq`):** Real-time KPI & revenue dashboard (`fl_chart`), KYC agent verification, dynamic category & promo banner management, and atomic agent payout approvals/refunds.

---

## ✨ Key Features

### 👤 Customer Application (`servicesphere`)
- **Dynamic Service Catalog:** Categories and promotional banners synced live from Firestore.
- **Multi-Quote Bidding:** Compare quotes, ratings, and notes from multiple agents before accepting.
- **Verified Experts Directory:** Filter verified agents by skill/category, inspect reviews, and request directly.
- **Double-OTP Security:** 6-digit Start Code and Completion Code for verified service delivery.
- **Payments & History:** Razorpay Test Mode & Cash checkout, dedicated **My Bookings** tabs (Active / Completed / Cancelled), one-tap **Book Again**, and push notification deep linking.

### 👷 Partner Application (`servicesphereagent`)
- **Nearby Job Feed:** Real-time job marketplace filtered by distance (`5 km`) and live categories.
- **Multi-Quote Bidding & Proof Photos:** Submit/update price quotes with notes and upload after-work completion photos.
- **Wallet & Escrow Withdrawals:** Razorpay wallet recharge, cash-job commission ledger, and UPI/bank withdrawal requests with live `PENDING` / `PAID` / `REJECTED` status tracking.

### 🛡️ Admin Panel (`servicespherehq`)
- **Command Center:** Live job, agent, and 10% commission revenue analytics.
- **KYC & Wallet Management:** Approve/reject agent verification and process manual wallet recharges.
- **Payouts & Promotions:** Pending + History payout ledger with atomic reject-and-refund transactions, dynamic category builder, and live promo banner editor.

---

## 🛠️ Tech Stack

| Component | Technology |
| :--- | :--- |
| **Frontend** | Flutter (Dart) |
| **Backend** | Firebase (Firestore, Cloud Functions, Firebase Storage) |
| **Auth** | Firebase Auth (Email OTP, Google Sign-In) |
| **Maps & Geo** | `flutter_map` (`latlong2`), `geolocator`, `geocoding` |
| **Payments** | `razorpay_flutter` (Sandbox / Test Mode) + Cash |
| **State & Reactivity** | Real-time Firestore `StreamBuilder`s & `StatefulWidget`s |
| **Notifications** | Firebase Cloud Messaging (`firebase_messaging`, `flutter_local_notifications`) |

---

> “Code is like humor. When you have to explain it, it’s bad.” – Cory House

Thanks for visiting! 🚀
