<!doctype html>
<html lang="fr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
  <title>SezaPay — Virements instantanés</title>
  <meta name="description" content="SezaPay : transferts portefeuille-à-portefeuille instantanés, paiements QR et remises transfrontalières avec frais transparents." />
  <meta name="theme-color" content="#0b1020" />
  <style>
    /* ===== Design tokens ===== */
    :root{
      --bg-0:#0b1020; --bg-1:#0f1730; --bg-2:#f7fbff;
      --surface:#ffffff; --ink:#0e1b2a; --ink-inv:#e9f2ff;
      --muted:#6b7b8d; --primary:#10a5ff; --primary-2:#7fd0ff; --border:#e6eef6;
      --radius:18px; --gap-1:8px; --gap-2:12px; --gap-3:16px; --gap-4:20px; --gap-5:28px; --gap-6:40px; --gap-7:56px;
      --shadow-lg:0 24px 80px rgba(16,165,255,.20);
      --shadow-md:0 14px 44px rgba(16,165,255,.16);
      --shadow-sm:0 8px 24px rgba(16,165,255,.12);
      --cardW:min(420px,92vw); --cardH:calc(var(--cardW)/1.6); --cardRadius:16px;
      --headerH:64px;
    }

    /* ===== Base ===== */
    *,*:before,*:after{box-sizing:border-box}
    html{scroll-behavior:smooth; overflow-x:hidden}
    body{
      margin:0; color:var(--ink);
      background:linear-gradient(180deg,var(--bg-1) 0%, var(--bg-2) 40%);
      font-family:Inter,system-ui,-apple-system,Segoe UI,Roboto,Helvetica,Arial,sans-serif;
      padding-top:var(--headerH); /* compensate fixed header */
      overflow-x:hidden; /* lock left-right move */
    }
    a{color:var(--primary);text-decoration:none}
    a:hover,a:focus{text-decoration:none}
    img{max-width:100%;display:block}
    .container{max-width:1200px;margin:0 auto;padding:0 var(--gap-4)}
    .btn{display:inline-flex;gap:10px;align-items:center;background:var(--primary);color:#fff;border:none;border-radius:12px;padding:12px 18px;box-shadow:var(--shadow-md);cursor:pointer;font-weight:700}
    .btn.ghost{background:transparent;color:var(--primary);border:1px solid var(--primary);box-shadow:none}
    .btn.small{padding:8px 12px;border-radius:10px;font-size:14px}
    .btn.pos{
      background:linear-gradient(135deg,#12c2ff 0%, #6be3ff 50%, #10a5ff 100%);
      color:#071623; position:relative; overflow:hidden;
      box-shadow:0 18px 46px rgba(16,165,255,.35);
      transition:transform .25s ease, box-shadow .25s ease, filter .25s ease;
    }
    .btn.pos::after{
      content:""; position:absolute; inset:-30% -50%;
      background:linear-gradient(120deg, rgba(255,255,255,0) 0%, rgba(255,255,255,.55) 50%, rgba(255,255,255,0) 100%);
      transform:translateX(-60%) rotate(8deg);
      transition:transform .6s ease;
      pointer-events:none;
    }
    .btn.pos:hover{transform:translateY(-2px); box-shadow:0 24px 70px rgba(16,165,255,.45); filter:saturate(1.05)}
    .btn.pos:hover::after{transform:translateX(60%) rotate(8deg)}
    .card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:20px}
    .muted{color:var(--muted)}
    :focus-visible{outline:3px solid var(--primary);outline-offset:2px;border-radius:8px}

    /* ===== Fixed Header (locked) ===== */
    .header{
      position:fixed; top:0; left:0; right:0; height:var(--headerH);
      background:linear-gradient(180deg,rgba(11,16,32,.92),rgba(11,16,32,.75));
      backdrop-filter:saturate(120%) blur(10px);
      border-bottom:1px solid rgba(255,255,255,.06); z-index:100;
    }
    .nav{height:var(--headerH); display:flex; align-items:center; justify-content:space-between; gap:16px}
    .brand{display:flex;align-items:center;gap:10px;color:var(--ink-inv);font-weight:800; white-space:nowrap}
    .brand img{width:36px;height:36px;border-radius:10px;object-fit:cover}
    .nav-links{display:flex;gap:18px;align-items:center}
    .nav-links a{color:var(--ink-inv);opacity:.9; white-space:nowrap}

    /* ===== Language dropdown ===== */
    .lang{position:relative; display:flex; align-items:center; gap:8px}
    .lang-toggle{
      display:inline-flex; align-items:center; gap:8px; background:rgba(255,255,255,.08);
      color:#fff; border:1px solid rgba(255,255,255,.12); padding:8px 12px; border-radius:10px; cursor:pointer;
    }
    .lang-caret{width:0;height:0;border-left:5px solid transparent;border-right:5px solid transparent;border-top:6px solid #fff; opacity:.9}
    .lang-menu{
      position:absolute; right:0; top:calc(100% + 8px);
      background:#0b1226; border:1px solid rgba(255,255,255,.12); border-radius:12px;
      box-shadow:var(--shadow-sm); min-width:160px; padding:6px; display:none;
    }
    .lang.open .lang-menu{display:block}
    .lang-item{
      width:100%; text-align:left; background:transparent; border:0; color:#e9f2ff;
      padding:10px 12px; border-radius:8px; cursor:pointer; display:flex; align-items:center; gap:8px;
    }
    .lang-item[aria-selected="true"]{background:rgba(255,255,255,.08); font-weight:800}

    /* ===== Mobile menu ===== */
    .menu-toggle{
      display:none; width:42px; height:42px; border-radius:10px; border:1px solid rgba(255,255,255,.14);
      background:rgba(255,255,255,.08); color:#fff; align-items:center; justify-content:center; cursor:pointer;
    }
    .hamburger{width:18px;height:2px;background:#fff;position:relative}
    .hamburger:before,.hamburger:after{content:"";position:absolute;left:0;right:0;height:2px;background:#fff}
    .hamburger:before{top:-6px}.hamburger:after{top:6px}

    .mobile-panel{
      position:fixed; top:var(--headerH); left:0; right:0; background:#0b1226; border-bottom:1px solid rgba(255,255,255,.12);
      display:none; z-index:90; padding:12px;
    }
    .mobile-panel.open{display:block}
    .mobile-links a{
      display:block; padding:12px 10px; color:#e9f2ff; border-radius:10px;
    }
    .mobile-links a:hover{background:rgba(255,255,255,.06)}
    .mobile-lang{margin-top:8px; border-top:1px solid rgba(255,255,255,.08); padding-top:8px}

    /* ===== Hero (kept) ===== */
    .hero-wrap{padding:var(--gap-6) 0 var(--gap-6);color:var(--ink-inv)}
    .hero{display:grid;grid-template-columns:1.1fr .9fr;gap:var(--gap-5);align-items:center}
    .badge{display:inline-block;background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.16);color:#d9edff;padding:6px 10px;border-radius:999px;font-size:12px;font-weight:700}
    .hero h1{font-size:48px;line-height:1.06;margin:var(--gap-2) 0}
    .hero p{font-size:18px;opacity:.88;margin:0 0 var(--gap-3)}
    .cta{display:flex;gap:12px;align-items:center;flex-wrap:wrap}
    .right-stack{display:grid;gap:14px}

    /* ===== Card ===== */
    .seza-card-wrap{ width:var(--cardW); max-width:100%; perspective:1000px; margin-inline:auto; }
    .sezacard{
      width:100%; height:var(--cardH); border-radius:var(--cardRadius);
      position:relative; transform-style:preserve-3d;
      transition:transform .6s cubic-bezier(.2,.9,.3,1), box-shadow .25s;
      box-shadow:0 24px 80px rgba(2,12,30,.55); user-select:none; cursor:pointer;
    }
    .seza-face{ position:absolute; inset:0; border-radius:inherit; backface-visibility:hidden; overflow:hidden; }
    .is-flipped{ transform: rotateY(180deg); }
    .seza-front{
      background:linear-gradient(135deg, rgba(16,165,255,0.95), rgba(11,30,56,0.95));
      padding:20px; color:#eaf8ff; box-shadow: inset 0 1px 0 rgba(255,255,255,0.06);
    }
    .seza-front::after{
      content:""; position:absolute; inset:0;
      background: radial-gradient(rgba(255,255,255,0.03) 1px, transparent 1px);
      background-size:6px 6px; mix-blend-mode:overlay; opacity:.5; pointer-events:none;
    }
    .seza-chip{ width:52px; height:40px; border-radius:6px; background:linear-gradient(180deg,#f6d27b,#e5b24e); box-shadow: inset 0 2px 6px rgba(0,0,0,.35) }
    .seza-number{ margin-top:16px; display:flex; gap:10px; flex-wrap:wrap; font:700 20px/1.2 ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Courier New", monospace; letter-spacing:3px; text-shadow:0 1px 0 rgba(0,0,0,.7), 0 2px 8px rgba(0,0,0,.45) }
    .seza-holder{ font-size:13px; font-weight:800; letter-spacing:.8px }
    .seza-exp{ font-size:13px; opacity:.9; }

    /* Always-visible balance + currency toggle + flip icon */
    .balance-chip{ position:absolute; right:14px; top:14px; background:rgba(255,255,255,.16); border:1px solid rgba(255,255,255,.25); padding:8px 12px; border-radius:12px; font-weight:800; color:#fff }
    .currency-toggle{ position:absolute; right:14px; top:52px; display:flex; gap:6px }
    .currency-toggle button{ background:rgba(255,255,255,.1); border:1px solid rgba(255,255,255,.25); color:#fff; font-weight:700; border-radius:999px; padding:4px 8px; cursor:pointer }
    .flip-hint{
      position:absolute; left:12px; top:12px; width:32px; height:32px; border-radius:999px;
      border:1px solid rgba(255,255,255,.3); background:rgba(255,255,255,.12); color:#fff; font-weight:900;
      display:grid; place-items:center; cursor:pointer; backdrop-filter: blur(4px);
    }

    .seza-back{ transform:rotateY(180deg); background: linear-gradient(135deg, rgba(8,28,48,0.98), rgba(6,16,34,0.98)); padding:18px; color:#fff }
    .seza-mag{ height:42px; background:linear-gradient(90deg,#0b0b0b,#1a1a1a); margin-top:8px; border-radius:4px }
    .seza-cvvbox{ background:#fff; padding:10px 14px; border-radius:6px; font-weight:800; color:#001428; letter-spacing:2px }

    /* Sections / grids */
    section.section{padding:var(--gap-6) 0}
    h2.section-title{margin:0 0 var(--gap-3);font-size:28px}
    .grid{display:grid;grid-template-columns:repeat(3,1fr);gap:18px}

    /* Footer */
    .footer{margin-top:44px;border-top:1px solid var(--border);padding:24px 0;color:var(--muted);font-size:14px;background:#fff}

    /* Responsive */
    @media (max-width:1060px){ .hero{grid-template-columns:1fr} }
    @media (max-width:840px){
      .grid{grid-template-columns:1fr}
      .nav-links{display:none}
      .container{padding:0 16px}
      .hero h1{font-size:40px}
      .menu-toggle{display:flex}
    }
    @media (max-width:680px){
      .hero h1{font-size:32px}
      .cta .btn{width:100%;justify-content:center}
    }
    @media (max-width:480px){
      .hero h1{font-size:28px}
      .btn{padding:10px 14px}
      .btn.small{padding:6px 10px;font-size:13px}
      .card{padding:16px}
      h2.section-title{font-size:24px}
    }
    /* --- Under Construction banner --- */
.uc-banner{
  background:linear-gradient(180deg,#fff7d6,#fff2bf);
  color:#5b4a00;
  border:1px solid #ffe08a;
  border-left:0;border-right:0;
  font-size:14px;
  padding:10px 16px;
}
.uc-banner .uc-emoji{margin-right:8px}
.uc-banner .uc-sep{margin:0 8px; opacity:.5}

/* Dark mode-ish header contrast (your header is dark) */
@media (prefers-color-scheme: dark){
  .uc-banner{
    background:linear-gradient(180deg,rgba(255,247,214,.95),rgba(255,242,191,.95));
    color:#3f3300;
    border-color:#ffd86a;
  }
}

/* Mobile tweaks */
@media (max-width:480px){
  .uc-banner{font-size:13px; padding:9px 14px}
  .uc-banner .uc-sep{display:none}
}

  </style>
</head>
<body>
  <!-- ===== Header (locked) ===== -->
  <header class="header" role="banner">
    <div class="container nav">
      <a class="brand" aria-label="Accueil Seza" href="#">
        <img src="logo1.png" alt="Seza logo" />
        <span>SezaPay</span>
      </a>

      <nav class="nav-links" aria-label="Primary">
        <a href="#Send.html">Send</a>
        <a href="https://www.seza.cash">Sezaca$h</a>
        <a href="#card.html">Card</a>
        <a href="#profile" data-i18n="nav.profile">Profil</a>
      </nav>

      <!-- Language dropdown + mobile toggle -->
      <div style="display:flex; align-items:center; gap:10px">
        <div class="lang" id="langRoot">
          <button class="lang-toggle" id="langToggle" aria-haspopup="menu" aria-expanded="false" aria-label="Changer la langue">
            <span id="langLabel">FR</span>
            <span class="lang-caret" aria-hidden="true"></span>
          </button>
          <div class="lang-menu" id="langMenu" role="menu" aria-label="Language">
            <button class="lang-item" role="menuitemradio" data-lang="fr" aria-selected="true">🇫🇷 FR — Français</button>
            <button class="lang-item" role="menuitemradio" data-lang="en" aria-selected="false">🇬🇧 EN — English</button>
            <button class="lang-item" role="menuitemradio" data-lang="ht" aria-selected="false">🇭🇹 HT — Kreyòl</button>
          </div>
        </div>

        <button class="menu-toggle" id="menuToggle" aria-label="Open menu" aria-expanded="false" aria-controls="mobilePanel">
          <span class="hamburger" aria-hidden="true"></span>
        </button>
      </div>
    </div>

    <!-- Mobile panel -->
    <div class="mobile-panel" id="mobilePanel">
      <nav class="mobile-links" aria-label="Mobile">
       <a href="#Send.html">Send</a>
        <a href="https://www.seza.cash">Sezaca$h</a>
        <a href="#card.html">Card</a>
        <a href="#profile" data-i18n="nav.profile">Profil</a></nav>
      <div class="mobile-lang">
        <div class="lang" style="width:100%">
          <button class="lang-toggle" id="langToggleMobile" aria-haspopup="menu" aria-expanded="false" style="width:100%; justify-content:space-between">
            <span id="langLabelMobile">FR</span>
            <span class="lang-caret" aria-hidden="true"></span>
          </button>
          <div class="lang-menu" id="langMenuMobile" role="menu" aria-label="Language">
            <button class="lang-item" role="menuitemradio" data-lang="fr" aria-selected="true">🇫🇷 FR — Français</button>
            <button class="lang-item" role="menuitemradio" data-lang="en" aria-selected="false">🇬🇧 EN — English</button>
            <button class="lang-item" role="menuitemradio" data-lang="ht" aria-selected="false">🇭🇹 HT — Kreyòl</button>
          </div>
        </div>
      </div>
    </div>
  </header>
  <div class="uc-banner" role="status" aria-live="polite">
  <span class="uc-emoji" aria-hidden="true">🏗️</span>
  <strong>Under construction</strong>
  <span class="uc-sep">•</span>
  We’re polishing a few sections. Some features may be limited.
</div>

  <!-- ===== FIRST SECTION ===== -->
  <section class="hero-wrap">
    <div class="container hero">
      <!-- Left copy -->
      <div>
        <span class="badge" data-i18n="badges.ht">Ciblé Haïti</span>
        <span class="badge" style="margin-left:8px">HTG • USD</span>
        <span class="badge" style="margin-left:8px" data-i18n="badges.agents">Réseau d’agents</span>
        <div style="height:8px"></div>
        <span class="badge" aria-label="Drapeau Haïti" title="Haïti">
          <svg width="24" height="16" viewBox="0 0 24 16" style="vertical-align:middle; border-radius:3px; overflow:hidden">
            <rect width="24" height="8" y="0" fill="#0d2b8c"/>
            <rect width="24" height="8" y="8" fill="#d21034"/>
          </svg>
          <span style="margin-left:6px" data-i18n="country.ht">Haïti</span>
        </span>
        <h1 data-i18n="hero.title">Virements portefeuille-à-portefeuille instantanés</h1>
        <p data-i18n="hero.subtitle">Envoyez et recevez en quelques secondes. Sécurité bancaire, faibles frais et assistance multilingue.</p>
        <div class="cta">
          <a class="btn" href="download.html" data-i18n="cta.download">Télécharger l’app</a>
          <a class="btn pos" href="https://api.seza.cash/reseller_ht.html?resellerId=Seza-0000" target="_blank" rel="noopener" data-i18n="cta.pos">🔗 POS Transfert</a>
          <a class="btn ghost" href="#fees" data-i18n="cta.fees">Voir les frais</a>
        </div>
      </div>

      <!-- Right: Card -->
      <div class="right-stack" aria-label="Aperçu carte SezaPay">
        <div class="seza-card-wrap">
          <div id="sezaCard" class="sezacard" role="img" aria-label="Carte SezaPay (avant)">
            <!-- FRONT -->
            <div class="seza-face seza-front">
              <button class="flip-hint" type="button" aria-label="Retourner la carte" title="Flip">⤾</button>

              <div style="display:flex;justify-content:space-between;align-items:center;">
                <div style="display:flex;gap:10px;align-items:center">
                  <div class="seza-chip" aria-hidden="true" title="Puce EMV"></div>
                  <div style="width:10px"></div>
                  <div style="font-weight:800;color:#eaf8ff">SezaPay</div>
                </div>
              </div>

              <div class="balance-chip" id="balanceChip">HTG 0,00</div>

              <div class="seza-number" aria-hidden="true" style="margin-top:20px">
                <div class="group">5264</div><div class="group">1020</div><div class="group">9831</div><div class="group">4452</div>
             
             </div>
             <br/>
             <br/>
              <div class="seza-holder" id="holderName" style="margin-top:10px">NOM TITULAIRE</div>
              <div class="seza-exp">11/28</div>
            </div>

            <!-- BACK -->
            <div class="seza-face seza-back" aria-hidden="true">
              <div style="height:10px"></div>
              <div class="seza-mag"></div>
              <div style="display:flex;justify-content:space-between;align-items:center;margin-top:18px">
                <div style="max-width:60%;color:rgba(255,255,255,0.9);font-size:13px">
                  <div style="font-weight:700;margin-bottom:6px" data-i18n="card.type">SezaPay — Débit</div>
                  <div style="font-size:12px;color:rgba(255,255,255,0.75)" data-i18n="card.find">Si trouvé, contactez l’assistance SezaPay.</div>
                </div>
                <div style="text-align:right">
                  <div style="font-size:12px;color:rgba(255,255,255,0.7)">CVV</div>
                  <div class="seza-cvvbox">123</div>
                </div>
              </div>
              <div style="position:absolute;right:12px;bottom:12px;font-size:10px;color:rgba(255,255,255,0.5)" data-i18n="card.issued">Émise par Seza Partners</div>
            </div>
          </div>
          <div class="muted" style="margin-top:6px" data-i18n="card.hint">Astuce : touchez la carte ou ⤾ pour la retourner.</div>
        </div>
      </div>
    </div>
  </section>

  <!-- ===== Features ===== -->
  <section class="section" id="features">
    <div class="container">
      <h2 class="section-title" data-i18n="features.title">Pourquoi SezaPay</h2>
      <div class="grid">
        <article class="card"><h4 data-i18n="features.f1.title">Transferts instantanés</h4><p class="muted" data-i18n="features.f1.body">L’argent circule en secondes entre portefeuilles Seza — 24/7.</p></article>
        <article class="card"><h4 data-i18n="features.f2.title">QR & liens de paiement</h4><p class="muted" data-i18n="features.f2.body">Soyez payé plus vite via QR codes et liens 1-clic.</p></article>
        <article class="card"><h4 data-i18n="features.f3.title">Sécurité bancaire</h4><p class="muted" data-i18n="features.f3.body">Données chiffrées, 2FA, liaison d’appareil, anti-fraude.</p></article>
      </div>
    </div>
  </section>

  <!-- ===== Live Currency Converter ===== -->
  <section class="section" id="converter">
    <div class="container">
      <h2 class="section-title" data-i18n="conv.title">Convertisseur de devises (taux en direct)</h2>
      <div class="card" style="background:#0e1a34;color:#d7e9ff">
        <div class="row" style="display:flex;gap:10px;flex-wrap:wrap">
          <input id="convAmount" type="number" min="0" step="0.01" placeholder="Montant" data-i18n-placeholder="conv.amountPH" style="flex:1;padding:12px;border-radius:12px;border:1px solid #1a2b4a;background:#0f2040;color:#cde6ff" />
          <select id="convFrom" style="padding:12px;border-radius:12px;border:1px solid #1a2b4a;background:#0f2040;color:#cde6ff">
            <option>USD</option><option selected>HTG</option><option>EUR</option>
          </select>
          <span style="align-self:center">→</span>
          <select id="convTo" style="padding:12px;border-radius:12px;border:1px solid #1a2b4a;background:#0f2040;color:#cde6ff">
            <option selected>USD</option><option>HTG</option><option>EUR</option>
          </select>
        </div>
        <div class="row" style="display:flex;gap:10px;justify-content:flex-end; margin-top:8px">
          <button class="btn" id="convBtn" data-i18n="conv.convert">Convertir</button>
          <button class="btn ghost" id="swapBtn" data-i18n="conv.swap">Inverser</button>
        </div>
        <div id="convResult" style="margin-top:8px;font-size:15px;color:#9acbff"></div>
        <div id="convRateMeta" style="margin-top:4px;font-size:12px;color:#7fb8ff"></div>
      </div>
    </div>
  </section>

  <!-- ===== Profile ===== -->
  <section class="section" id="profile">
    <div class="container">
      <h2 class="section-title" data-i18n="profile.title">Profil de la carte</h2>
      <div class="card" style="display:grid;gap:12px">
        <label>
          <span data-i18n="profile.nameLabel">Nom sur la carte</span><br/>
          <input id="nameInput" type="text" placeholder="Ex. SEREINA M. EXIME" data-i18n-placeholder="profile.namePH" style="width:100%;padding:12px;border:1px solid var(--border);border-radius:12px" />
        </label>
        <div style="display:flex;gap:10px;flex-wrap:wrap">
          <label style="flex:1">
            <span data-i18n="profile.balanceLabel">Solde</span><br/>
            <input id="balanceInput" type="number" step="0.01" min="0" placeholder="0.00" style="width:100%;padding:12px;border:1px solid var(--border);border-radius:12px" />
          </label>
          <label style="flex:1">
            <span data-i18n="profile.currencyLabel">Devise du solde</span><br/>
            <select id="balanceCurrency" style="width:100%;padding:12px;border:1px solid var(--border);border-radius:12px">
              <option>HTG</option><option>USD</option><option>EUR</option>
            </select>
          </label>
        </div>
        <div style="display:flex;gap:10px;flex-wrap:wrap;justify-content:flex-end">
          <button class="btn" id="saveProfile" data-i18n="profile.save">Enregistrer</button>
          <button class="btn ghost" id="resetProfile" data-i18n="profile.reset">Réinitialiser</button>
        </div>
        <div class="muted" style="font-size:12px" data-i18n="profile.note">Réglages mémorisés dans ce navigateur.</div>
      </div>
    </div>
  </section>

  <!-- ===== Fees ===== -->
  <section class="section" id="fees">
    <div class="container">
      <h2 class="section-title" data-i18n="fees.title">Frais & limites de carte</h2>
      <div class="card">
        <table style="width:100%;border-collapse:separate;border-spacing:0;border:1px solid var(--border);border-radius:14px;overflow:hidden">
          <thead>
            <tr style="background:#f4f9ff">
              <th style="padding:12px 14px;text-align:left" data-i18n="fees.col.op">Opération</th>
              <th style="padding:12px 14px;text-align:left" data-i18n="fees.col.fee">Frais</th>
              <th style="padding:12px 14px;text-align:left" data-i18n="fees.col.lim">Limites</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.virtual">Émission de carte virtuelle</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)"><b data-i18n="fees.free">Gratuit</b></td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.virtualLim">Instantané, KYC palier 1</td>
            </tr>
            <tr>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.physical">Carte physique</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)">$5</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.ship">Expédition 7–10 jours</td>
            </tr>
            <tr>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.fx">Achats internationaux (FX)</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)">1% + spread FX</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.limits">Limites par compte</td>
            </tr>
            <tr>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.atm">Retrait DAB</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)">$2 US / $3 intl.</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)">$200/jour (Palier 1)</td>
            </tr>
            <tr>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.replace">Remplacement de carte</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)">$5</td>
              <td style="padding:12px 14px;border-top:1px solid var(--border)" data-i18n="fees.rows.stdShip">Livraison standard</td>
            </tr>
          </tbody>
        </table>
        <p class="muted" style="margin:10px 0 0" data-i18n="fees.note">* Prix et limites varient selon le pays et le niveau de vérification.</p>
      </div>
    </div>
  </section>

  <!-- ===== Footer ===== -->
  <footer class="footer">
    <div class="container" style="display:flex;align-items:center;justify-content:space-between;gap:14px;flex-wrap:wrap">
      <div>© <span id="year"></span> Seza • <span data-i18n="footer.all">Tous droits réservés.</span></div>
      <div style="display:flex;gap:12px">
        <a href="/privacy" data-i18n="footer.privacy">Confidentialité</a>
        <a href="/terms" data-i18n="footer.terms">Conditions</a>
        <a href="mailto:support@seza.app" data-i18n="footer.support">Support</a>
      </div>
    </div>
  </footer>

  <script>
    /* -------- Translations -------- */
    const I18N = {
      fr: {
        "nav.features":"Pourquoi",
        "nav.transfer":"Transfert",
        "nav.fees":"Frais",
        "nav.profile":"Profil",

        "badges.ht":"Ciblé Haïti",
        "badges.agents":"Réseau d’agents",
        "country.ht":"Haïti",

        "hero.title":"Virements portefeuille-à-portefeuille instantanés",
        "hero.subtitle":"Envoyez et recevez en quelques secondes. Sécurité bancaire, faibles frais et assistance multilingue.",

        "cta.download":"Télécharger l’app",
        "cta.pos":"🔗 POS Transfert",
        "cta.fees":"Voir les frais",

        "card.type":"SezaPay — Débit",
        "card.find":"Si trouvé, contactez l’assistance SezaPay.",
        "card.issued":"Émise par Seza Partners",
        "card.hint":"Astuce : touchez la carte ou ⤾ pour la retourner.",

        "features.title":"Pourquoi SezaPay",
        "features.f1.title":"Transferts instantanés",
        "features.f1.body":"L’argent circule en secondes entre portefeuilles Seza — 24/7.",
        "features.f2.title":"QR & liens de paiement",
        "features.f2.body":"Soyez payé plus vite via QR codes et liens 1-clic.",
        "features.f3.title":"Sécurité bancaire",
        "features.f3.body":"Données chiffrées, 2FA, liaison d’appareil, anti-fraude.",

        "conv.title":"Convertisseur de devises (taux en direct)",
        "conv.amountPH":"Montant",
        "conv.convert":"Convertir",
        "conv.swap":"Inverser",

        "profile.title":"Profil de la carte",
        "profile.nameLabel":"Nom sur la carte",
        "profile.namePH":"Ex. SEREINA M. EXIME",
        "profile.balanceLabel":"Solde",
        "profile.currencyLabel":"Devise du solde",
        "profile.save":"Enregistrer",
        "profile.reset":"Réinitialiser",
        "profile.note":"Réglages mémorisés dans ce navigateur.",

        "fees.title":"Frais & limites de carte",
        "fees.col.op":"Opération",
        "fees.col.fee":"Frais",
        "fees.col.lim":"Limites",
        "fees.rows.virtual":"Émission de carte virtuelle",
        "fees.free":"Gratuit",
        "fees.rows.virtualLim":"Instantané, KYC palier 1",
        "fees.rows.physical":"Carte physique",
        "fees.rows.ship":"Expédition 7–10 jours",
        "fees.rows.fx":"Achats internationaux (FX)",
        "fees.rows.limits":"Limites par compte",
        "fees.rows.atm":"Retrait DAB",
        "fees.rows.replace":"Remplacement de carte",
        "fees.rows.stdShip":"Livraison standard",
        "fees.note":"* Prix et limites varient selon le pays et le niveau de vérification.",

        "footer.all":"Tous droits réservés.",
        "footer.privacy":"Confidentialité",
        "footer.terms":"Conditions",
        "footer.support":"Support"
      },
      en: {
        "nav.features":"Why",
        "nav.transfer":"Transfer",
        "nav.fees":"Fees",
        "nav.profile":"Profile",

        "badges.ht":"Haiti Focused",
        "badges.agents":"Agent network",
        "country.ht":"Haiti",

        "hero.title":"Instant wallet-to-wallet transfers",
        "hero.subtitle":"Send and receive in seconds. Bank-grade security, low fees, and multilingual support.",

        "cta.download":"Download App",
        "cta.pos":"🔗 POS Transfer",
        "cta.fees":"See fees",

        "card.type":"SezaPay — Debit",
        "card.find":"If found, please contact SezaPay Support.",
        "card.issued":"Issued by Seza Partners",
        "card.hint":"Tip: tap the card or ⤾ to flip.",

        "features.title":"Why SezaPay",
        "features.f1.title":"Instant transfers",
        "features.f1.body":"Money moves in seconds between Seza wallets — 24/7.",
        "features.f2.title":"QR & payment links",
        "features.f2.body":"Get paid faster via QR codes and 1-click links.",
        "features.f3.title":"Bank-grade security",
        "features.f3.body":"Encrypted data, 2FA, device binding, anti-fraud.",

        "conv.title":"Currency converter (live rates)",
        "conv.amountPH":"Amount",
        "conv.convert":"Convert",
        "conv.swap":"Swap",

        "profile.title":"Card profile",
        "profile.nameLabel":"Name on card",
        "profile.namePH":"e.g., SEREINA M. EXIME",
        "profile.balanceLabel":"Balance",
        "profile.currencyLabel":"Balance currency",
        "profile.save":"Save",
        "profile.reset":"Reset",
        "profile.note":"Settings are stored in this browser.",

        "fees.title":"Card fees & limits",
        "fees.col.op":"Operation",
        "fees.col.fee":"Fee",
        "fees.col.lim":"Limits",
        "fees.rows.virtual":"Virtual card issuance",
        "fees.free":"Free",
        "fees.rows.virtualLim":"Instant, KYC tier 1",
        "fees.rows.physical":"Physical card",
        "fees.rows.ship":"Shipping 7–10 days",
        "fees.rows.fx":"International purchases (FX)",
        "fees.rows.limits":"Per-account limits",
        "fees.rows.atm":"ATM withdrawal",
        "fees.rows.replace":"Card replacement",
        "fees.rows.stdShip":"Standard delivery",
        "fees.note":"* Prices and limits vary by country and verification level.",

        "footer.all":"All rights reserved.",
        "footer.privacy":"Privacy",
        "footer.terms":"Terms",
        "footer.support":"Support"
      },
      ht: {
        "nav.features":"Poukisa",
        "nav.transfer":"Transfè",
        "nav.fees":"Frè",
        "nav.profile":"Pwofil",

        "badges.ht":"Vize Ayiti",
        "badges.agents":"Rezo ajan",
        "country.ht":"Ayiti",

        "hero.title":"Transfè bous-a-bous imedya",
        "hero.subtitle":"Voye epi resevwa an kèk segonn. Sekirite nivo bank, frè ba, ak sipò plizyè lang.",

        "cta.download":"Telechaje App la",
        "cta.pos":"🔗 Transfè POS",
        "cta.fees":"Gade frè yo",

        "card.type":"SezaPay — Debi",
        "card.find":"Si ou jwenn kat la, kontakte Sipò SezaPay.",
        "card.issued":"Pibliye pa Seza Partners",
        "card.hint":"Konsèy: tape kat la oswa ⤾ pou vire.",

        "features.title":"Poukisa SezaPay",
        "features.f1.title":"Transfè imedya",
        "features.f1.body":"Lajan deplase an kèk segonn ant bous Seza — 24/7.",
        "features.f2.title":"QR & lyen peman",
        "features.f2.body":"Resevwa lajan pi vit ak QR ak lyen 1-klike.",
        "features.f3.title":"Sekirite nivo bank",
        "features.f3.body":"Done chiffres, 2FA, aparèy mare, anti-fwod.",

        "conv.title":"Konvètisè lajan (taux an dirèk)",
        "conv.amountPH":"Kantite",
        "conv.convert":"Konvèti",
        "conv.swap":"Ranvèse",

        "profile.title":"Pwofil kat la",
        "profile.nameLabel":"Non sou kat la",
        "profile.namePH":"egz., SEREINA M. EXIME",
        "profile.balanceLabel":"Sòld",
        "profile.currencyLabel":"Lajan sòld la",
        "profile.save":"Sere",
        "profile.reset":"Reyinisyalize",
        "profile.note":"Paramèt yo sove nan navigatè sa a.",

        "fees.title":"Frè & limit kat",
        "fees.col.op":"Operasyon",
        "fees.col.fee":"Frè",
        "fees.col.lim":"Limit",
        "fees.rows.virtual":"Emisyon kat vityèl",
        "fees.free":"Gratis",
        "fees.rows.virtualLim":"Istwa, KYC nivo 1",
        "fees.rows.physical":"Kat fizik",
        "fees.rows.ship":"Livrezon 7–10 jou",
        "fees.rows.fx":"Acha entènasyonal (FX)",
        "fees.rows.limits":"Limit pa kont",
        "fees.rows.atm":"Retire nan ATM",
        "fees.rows.replace":"Ranplasman kat",
        "fees.rows.stdShip":"Livrezon estanda",
        "fees.note":"* Pri ak limit depann de peyi ak nivo verifikasyon.",

        "footer.all":"Tout dwa rezève.",
        "footer.privacy":"Konfidansyalite",
        "footer.terms":"Tèm",
        "footer.support":"Sipò"
      }
    };

    /* -------- i18n helpers -------- */
    function applyI18n(lang){
      const dict = I18N[lang] || I18N.fr;

      // Text nodes
      document.querySelectorAll("[data-i18n]").forEach(el=>{
        const k = el.getAttribute("data-i18n");
        if (dict[k]) el.textContent = dict[k];
      });

      // Placeholders
      document.querySelectorAll("[data-i18n-placeholder]").forEach(el=>{
        const k = el.getAttribute("data-i18n-placeholder");
        if (dict[k]) el.setAttribute("placeholder", dict[k]);
      });

      // Update lang labels
      const label = (lang==="fr"?"FR":lang==="en"?"EN":"HT");
      document.getElementById("langLabel").textContent = label;
      document.getElementById("langLabelMobile").textContent = label;

      // HTML lang
      document.documentElement.lang = lang || "fr";
    }

    function setLang(lang){
      const chosen = ["fr","en","ht"].includes(lang) ? lang : "fr";
      localStorage.setItem("seza_lang", chosen);

      // reflect selection in both dropdowns
      document.querySelectorAll('.lang-menu .lang-item').forEach(btn=>{
        btn.setAttribute("aria-selected", String(btn.dataset.lang===chosen));
      });

      applyI18n(chosen);
    }

    // Init language
    setLang(localStorage.getItem("seza_lang") || "fr");

    // Wire dropdowns (desktop + mobile share same handlers)
    function wireLangDropdown(toggleId, menuId, labelId){
      const toggle = document.getElementById(toggleId);
      const menu   = document.getElementById(menuId);
      const root   = toggle.parentElement;

      function close(){ root.classList.remove("open"); toggle.setAttribute("aria-expanded","false"); }
      function open(){ root.classList.add("open"); toggle.setAttribute("aria-expanded","true"); }

      toggle.addEventListener("click", (e)=>{ e.stopPropagation(); root.classList.contains("open") ? close() : open(); });
      menu.querySelectorAll(".lang-item").forEach(btn=>{
        btn.addEventListener("click", (e)=>{
          e.stopPropagation();
          const lang = btn.dataset.lang;
          setLang(lang);
          close();
        });
      });
      document.addEventListener("click", (e)=>{ if (!root.contains(e.target)) close(); });
      document.addEventListener("keydown", (e)=>{ if (e.key==="Escape") close(); });
    }
    wireLangDropdown("langToggle","langMenu","langLabel");
    wireLangDropdown("langToggleMobile","langMenuMobile","langLabelMobile");

    /* -------- Mobile menu -------- */
    const menuToggle = document.getElementById("menuToggle");
    const mobilePanel = document.getElementById("mobilePanel");
    function setMenu(open){
      mobilePanel.classList.toggle("open", open);
      menuToggle.setAttribute("aria-expanded", String(open));
    }
    menuToggle.addEventListener("click", ()=> setMenu(!mobilePanel.classList.contains("open")));
    // close on link click
    mobilePanel.querySelectorAll("a").forEach(a => a.addEventListener("click", ()=> setMenu(false)));
    // tap outside to close
    document.addEventListener("click", (e)=>{
      const header = document.querySelector(".header");
      if (!header.contains(e.target) && mobilePanel.classList.contains("open")) setMenu(false);
    });
    // Esc to close
    document.addEventListener("keydown", (e)=>{ if (e.key==="Escape") setMenu(false); });

    /* -------- Card flip + profile + balance (kept) -------- */
    const card = document.getElementById("sezaCard");
    card.addEventListener("click", ()=> card.classList.toggle("is-flipped"));
    const flipBtn = document.querySelector(".flip-hint");
    flipBtn.addEventListener("click", (e)=>{ e.stopPropagation(); card.classList.toggle("is-flipped"); });

    const holderNameEl = document.getElementById("holderName");
    const balanceChip = document.getElementById("balanceChip");
    const nameInput = document.getElementById("nameInput");
    const balanceInput = document.getElementById("balanceInput");
    const balanceCurrency = document.getElementById("balanceCurrency");

    function fmt(amount, cur){
      const n = Number(amount||0);
      try { return new Intl.NumberFormat(document.documentElement.lang, {style:"currency", currency:cur}).format(n); }
      catch { return `${cur} ${n.toFixed(2)}`; }
    }
    function loadProfile(){
      const p = JSON.parse(localStorage.getItem("seza_profile")||"{}");
      const name = p.name || "NOM TITULAIRE";
      const bal = (p.balance ?? 0);
      const cur = p.currency || "HTG";
      holderNameEl.textContent = name.toUpperCase();
      if (nameInput) nameInput.value = (name==="NOM TITULAIRE") ? "" : name;
      if (balanceInput) balanceInput.value = bal;
      if (balanceCurrency) balanceCurrency.value = cur;
      balanceChip.textContent = `${fmt(bal, cur)}`;
    }
    function saveProfile(){
      const p = {
        name: (nameInput?.value || "NOM TITULAIRE").trim(),
        balance: parseFloat(balanceInput?.value || "0"),
        currency: balanceCurrency?.value || "HTG"
      };
      localStorage.setItem("seza_profile", JSON.stringify(p));
      loadProfile();
    }
    function resetProfile(){
      localStorage.removeItem("seza_profile");
      loadProfile();
    }
    document.getElementById("saveProfile")?.addEventListener("click", saveProfile);
    document.getElementById("resetProfile")?.addEventListener("click", resetProfile);
    document.querySelectorAll(".currency-toggle button").forEach(b=>{
      b.addEventListener("click", ()=>{
        if (balanceCurrency) balanceCurrency.value = b.dataset.currency;
        saveProfile();
      });
    });
    loadProfile();

    /* -------- Converter (live rates) -------- */
    const amountEl = document.getElementById("convAmount");
    const fromEl   = document.getElementById("convFrom");
    const toEl     = document.getElementById("convTo");
    const convBtn  = document.getElementById("convBtn");
    const swapBtn  = document.getElementById("swapBtn");
    const resultEl = document.getElementById("convResult");
    const rateMeta = document.getElementById("convRateMeta");

    function fmtCur(n, cur){ try{ return new Intl.NumberFormat(document.documentElement.lang,{style:'currency',currency:cur}).format(n);}catch(e){return `${cur} ${(+n).toFixed(2)}`;} }

    async function convert(){
      const amt = parseFloat(amountEl?.value || "0");
      const from = fromEl?.value; const to = toEl?.value;
      if (!amt || amt<=0) { if(resultEl) resultEl.textContent=""; if(rateMeta) rateMeta.textContent=""; return; }
      try{
        const r = await fetch(`https://api.exchangerate.host/convert?from=${encodeURIComponent(from)}&to=${encodeURIComponent(to)}&amount=${amt}`);
        const j = await r.json();
        if (j && j.result!=null){
          const out = +j.result;
          resultEl.textContent = `${amt} ${from} = ${fmtCur(out,to)}`;
          const rate = j.info?.rate ?? (out/amt);
          const d = j.date ? new Date(j.date+"T00:00:00Z") : new Date();
          rateMeta.textContent = `Taux: 1 ${from} ≈ ${rate.toFixed(4)} ${to} • ${d.toISOString().slice(0,10)}`;
        } else { resultEl.textContent = "—"; rateMeta.textContent=""; }
      }catch(e){ resultEl.textContent = "Erreur réseau. Réessayez."; rateMeta.textContent=""; }
    }
    convBtn?.addEventListener("click", convert);
    swapBtn?.addEventListener("click", ()=>{ const a=fromEl.value; fromEl.value=toEl.value; toEl.value=a; convert(); });
    amountEl?.addEventListener("input", ()=>{ if (amountEl.value && Number(amountEl.value)>0) convert(); });
    fromEl?.addEventListener("change", convert);
    toEl?.addEventListener("change", convert);

    /* -------- Footer year -------- */
    document.getElementById('year').textContent = new Date().getFullYear();
  </script>

  <!-- ===== Runtime legal links injection (added) ===== -->
  <script>
  (function(){
    const L = (document.documentElement.lang || 'fr').toLowerCase();
    const TMAP = {
      fr: {
        legal: "Légal",
        privacy: "Confidentialité",
        terms: "Conditions",
        aml: "AML/KYC",
        licensing: "Partenaires & Licences",
        risk: "Risques & Fraude",
        refunds: "Remboursements"
      },
      en: {
        legal: "Legal",
        privacy: "Privacy",
        terms: "Terms",
        aml: "AML/KYC",
        licensing: "Licensing & Partners",
        risk: "Risk & Fraud",
        refunds: "Refunds"
      },
      ht: {
        legal: "Lejislasyon",
        privacy: "Konfidansyalite",
        terms: "Tèm",
        aml: "AML/KYC",
        licensing: "Lisans & Patnè",
        risk: "Risk & Fwod",
        refunds: "Ranbousman"
      }
    };
    const t = TMAP[L] || TMAP.fr;

    function createLink(href, text){
      const el = document.createElement('a');
      el.href = href; el.textContent = text;
      return el;
    }

    function ensureNavLegal(){
      const navRow = document.querySelector('.nav .nav-links');
      if (!navRow) return;
      if (!navRow.querySelector('[data-legal-link]')) {
        const link = createLink('/legal/index.html', t.legal);
        link.setAttribute('data-legal-link','1');
        navRow.appendChild(link);
      }
    }

    function wireFooter(){
      const footerLinks = document.querySelector('footer .container > div:last-child');
      if (!footerLinks) return;

      // Update existing Privacy/Terms labels to point to legal pages
      const map = {
        [t.privacy]: '/legal/privacy.html',
        [t.terms]: '/legal/terms.html'
      };
      footerLinks.querySelectorAll('a').forEach(el=>{
        const label = (el.textContent || '').trim();
        if (map[label]) el.href = map[label];
      });

      // Append missing legal links
      const needed = [
        ['/legal/aml.html', t.aml],
        ['/legal/licensing.html', t.licensing],
        ['/legal/risk.html', t.risk],
        ['/legal/refunds.html', t.refunds],
      ];
      needed.forEach(([href, text])=>{
        const exists = Array.from(footerLinks.querySelectorAll('a')).some(x => (x.getAttribute('href')||'').endsWith(href));
        if (!exists) footerLinks.appendChild(createLink(href, text));
      });
    }

    function wireMobile(){
      const mob = document.querySelector('.mobile-panel .mobile-links');
      if (!mob) return;
      const addIfMissing = (href, text) => {
        const exists = Array.from(mob.querySelectorAll('a')).some(x => (x.getAttribute('href')||'').endsWith(href));
        if (!exists) mob.appendChild(createLink(href, text));
      };
      addIfMissing('/legal/index.html', t.legal);
      addIfMissing('/legal/privacy.html', t.privacy);
      addIfMissing('/legal/terms.html', t.terms);
      addIfMissing('/legal/aml.html', t.aml);
      addIfMissing('/legal/licensing.html', t.licensing);
      addIfMissing('/legal/risk.html', t.risk);
      addIfMissing('/legal/refunds.html', t.refunds);
    }

    if (document.readyState === 'loading'){
      document.addEventListener('DOMContentLoaded', ()=>{ ensureNavLegal(); wireFooter(); wireMobile(); });
    } else {
      ensureNavLegal(); wireFooter(); wireMobile();
    }
  })();
  </script>
</body>
</html>
