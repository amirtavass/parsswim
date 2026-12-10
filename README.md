# 🏊‍♂️ Pars Swim - Professional Swimming Instructor Platform

A comprehensive full-stack web application for swimming instructors built with **Next.js 15** and **Node.js/Express**, featuring class management, multi-language support, e-commerce and integrated payment processing.

## 🌐 Live Demo

**Main Website**: [https://parsswim.dev/](https://parsswim.dev/) (Cloudflare
Worker cutover pending)

**Current Azure preview**:
[https://parsswim-web.azurewebsites.net/](https://parsswim-web.azurewebsites.net/)

## 🎯 About

Pars Swim is a complete swimming instruction management platform that combines professional coaching services with an integrated e-commerce store. The platform serves both swimming instructors and students with comprehensive booking, payment, and management features.

## 📱 Screenshots

**Homepage with Hero Section**

<!-- Add your screenshot here -->

![Homepage]
![alt text](image.png)

**Products Shop**

<!-- Add your screenshot here -->

![Products]
![alt text](image-3.png)

**Student Dashboard**

<!-- Add your screenshot here -->

![alt text](image-1.png)

## ✨ Features

### 🏠 **Frontend Features**

- **Bilingual Support**: English (default) and Persian/Farsi with RTL layout
- **Responsive Design**: Mobile-first approach with modern UI/UX
- **Hero Section**: Dynamic sliding hero with professional imagery
- **Class Booking System**: Real-time availability and registration
- **E-commerce Store**: Swimming equipment and accessories shop
- **Student Dashboard**: Personalized interface with booking history
- **Coach Resume**: Professional qualifications and experience showcase
- **Educational Articles**: Swimming technique guides and tips

### 🛡️ **Authentication & Security**

- **Multi-role System**: Student, Admin roles
- **JWT Authentication**: Secure token-based authentication
- **Protected Routes**: Role-based access control

### 💰 **Payment & E-commerce**

- **Shopping Cart**: Add to cart and checkout functionality
- **Product Management**: Complete CRUD operations for products

### 👨‍🏫 **Admin Panel**

- **Student Management**: Registration overview and user management
- **Class Management**: Create, edit, and manage swimming classes
- **Product Management**: Add/edit products with image upload
- **Payment Tracking**: Monitor transactions and payments
- **Analytics Dashboard**: Student registration and revenue insights

### 🏊‍♂️ **Class Management**

- **Multiple Class Types**: Private lessons, group classes, trial sessions
- **Flexible Scheduling**: Date and time management for instructors
- **Registration System**: Automated enrollment and confirmation

## 🛠 Tech Stack

### Frontend

- **Framework**: Next.js 15 (App Router)
- **Styling**: Tailwind CSS
- **Language**: Multi-language support (English/Persian)
- **Font**: Vazirmatn (Persian) + Poppins (English), self-hosted via @fontsource
- **Icons**: React Icons
- **State Management**: React Query + Context API
- **HTTP Client**: Axios

### Backend

- **Runtime**: Node.js
- **Framework**: Express.js
- **Database**: MongoDB with Mongoose ODM
- **Authentication**: JWT + Passport.js
- **File Upload**: Multer
- **Validation**: Express Validator
- **Security**: Helmet, CORS, Rate Limiting

### Infrastructure

- **Hosting**: Azure App Service **F1 (Free, Linux, Node 22)** in Italy North — Next.js and Express in one app via PM2
- **Database**: **Azure DocumentDB Free Tier** (MongoDB-compatible), Switzerland North
- **File Storage**: **AWS S3** (`eu-north-1`) through a provider-agnostic S3 layer
- **DNS / TLS / proxy**: **Cloudflare** (Worker host-rewrite to the App Service, free)
- **Cost**: ~$0/month (App Service F1 and DocumentDB free; S3 pennies)

See [docs/architecture-options.md](docs/architecture-options.md) for the deployed
architecture and [docs/important-details.md](docs/important-details.md) for
operational details.

## 🚀 Getting Started

### Prerequisites

- Node.js 20+ (production runs Node 22 on App Service)
- A MongoDB-compatible database (local MongoDB, DocumentDB, or Atlas)
- npm

### Repository layout

This repository is a monorepo: the Next.js frontend is at the root and the
Express API is in `backend/`.

```bash
git clone https://github.com/amirtavass/arman-portfolio.git
cd arman-portfolio
npm install                 # installs frontend + backend deps (postinstall)
```

### Backend Setup

1. Install dependencies (if not already installed by the root `postinstall`):

```bash
npm --prefix backend ci
```

2. Create `backend/.env` (see `backend/.env.example`):

```bash
MONGODB_URL=your_mongodb_connection_string
PORT=4000
NODE_ENV=development
SESSION_SECRET=your_session_secret
COOKIE_SECRET=your_cookie_secret
# Optional: S3 storage (otherwise local disk is used)
S3_REGION=eu-north-1
S3_UPLOADS_BUCKET=parsswim-uploads-amir
S3_ACCESS_KEY_ID=...
S3_SECRET_ACCESS_KEY=...
S3_PUBLIC_BASE_URL=https://parsswim-uploads-amir.s3.eu-north-1.amazonaws.com
```

3. Seed the database (optional):

```bash
cd backend
node database-seeder.js
```

4. Start the API:

```bash
npm run dev
```

### Frontend Setup

1. Configure `.env.local`:

```bash
NEXT_PUBLIC_API_URL=http://localhost:4000
```

2. Run the development server:

```bash
npm run dev
```

3. Open [http://localhost:3000](http://localhost:3000) to view the application.

> In production the frontend calls the API on the same origin: Next rewrites
> `/api/*` and `/uploads/*` to Express, so `NEXT_PUBLIC_API_URL` is not needed
> (and should stay unset).

## 📱 Application Structure

```
Frontend Pages:
/                   # Landing page with hero and services
/articles          # Swimming technique guides
/products          # E-commerce shop
/register          # Student registration form
/login             # Student login
/dashboard         # Student dashboard
/admin             # Admin panel
/admin/login       # Admin authentication

Backend API Routes:
/api/auth          # Authentication endpoints
/api/users         # User management
/api/classes       # Class CRUD operations
/api/products      # Product management
/api/registrations # Class registrations
/api/payments      # Payment processing
/api/admin         # Admin operations
```

## 🎨 Design Features

- **Modern UI/UX**: Clean, professional interface with smooth animations
- **Accessibility**: Semantic HTML, proper contrast, and keyboard navigation
- **RTL Support**: Complete right-to-left layout for Persian content
- **Mobile Responsive**: Optimized for all device sizes
- **Performance**: Optimized images, lazy loading, and efficient caching
- **SEO Optimized**: Proper meta tags, structured data, and sitemap

## 🔧 Advanced Features

### Multi-language Implementation

- Context-based language switching
- RTL/LTR layout support
- Localized date and number formatting
- Dynamic content translation

### Real-time Updates

- Live class availability updates
- Real-time payment status
- Instant registration confirmations

### Security Features

- Input sanitization and validation
- SQL injection prevention
- XSS protection
- Rate limiting
- Secure file uploads

## 🚀 Deployment

Production runs as a single Linux **Azure App Service F1 (Free)** app that owns
both Next.js and Express (`pm2-runtime`), backed by **Azure DocumentDB Free
Tier** and **AWS S3**, fronted by **Cloudflare**.

```powershell
# Build the deployment zip and deploy (Oryx builds on the host)
powershell -ExecutionPolicy Bypass -File scripts\deploy-appservice.ps1
```

- App: `parsswim-web` (plan `parsswim-plan-free-it`, Italy North, Node 22)
- Health: `https://parsswim-web.azurewebsites.net/api/health`
- Database: `MONGODB_URL` must include the database name (`/parsswim`)
- Images: uploaded to S3 via `node scripts/migrate-uploads-to-s3.js`
- Custom domain: Cloudflare Worker host-rewrite (F1 does not support custom
  domains); add a 5-minute cron ping to `/api/health` to avoid cold starts

Full runbook: [docs/important-details.md](docs/important-details.md) and
[docs/objectives.md](docs/objectives.md).

## 📊 Performance Optimizations

- **Image Optimization**: Next.js Image component with proper sizing
- **Code Splitting**: Automatic route-based code splitting
- **Caching**: Browser caching and API response caching
- **Bundle Analysis**: Optimized bundle size and tree shaking
- **Database Indexing**: Proper MongoDB indexes for queries

## 🔐 Security Considerations

- Environment variable protection
- CORS configuration
- Helmet.js security headers
- Input validation and sanitization
- JWT token expiration
- Password hashing with bcrypt

## 📧 Contact & Support

**Developer**: Amir Tavassoli

- **Portfolio**: [https://amir-portfolio-zeta.vercel.app/](https://amir-portfolio-zeta.vercel.app/)
- **Email**: [amirtavass62@gmail.com](mailto:amirtavass62@gmail.com)
- **Website**: [https://parsswim.dev](https://parsswim.dev)

---

## 🏊‍♂️ For Swimming Instructors

This platform is specifically designed for swimming coaches and aquatic instructors who want to:

- **Streamline Operations**: Manage classes, students, and payments in one place
- **Increase Revenue**: Sell equipment and offer various class types
- **Professional Presence**: Showcase qualifications and build credibility
- **Student Experience**: Provide modern, user-friendly booking system
- **Business Growth**: Analytics and insights for business decisions

---

## 🔧 For Developers

This project demonstrates advanced full-stack development including:

- **Modern React Patterns**: Hooks, Context, Custom hooks
- **Next.js Best Practices**: App Router, Image optimization, SEO
- **Backend Architecture**: RESTful APIs, middleware, error handling
- **Database Design**: MongoDB schemas, relationships, indexing
- **Authentication Flow**: JWT implementation, role-based access
- **Payment Integration**: Secure transaction handling
- **Multi-language Support**: i18n implementation with RTL
- **DevOps**: Deployment, environment configuration, monitoring

**Perfect for**: Swimming instructors, fitness trainers, sports coaches, or any service-based business requiring comprehensive booking and e-commerce functionality.

---

## 📄 License

This project is proprietary software. All rights reserved.

---

_Professional swimming instruction management platform - Built with modern web technologies for optimal performance and user experience._
