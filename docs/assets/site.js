/* Klaw v3.2.0 — landing page interactions (i18n, nav, 3D story scrub). */
(function () {
  'use strict';

  var doc = document.documentElement;
  var I18N = window.KLAW_I18N || {};
  var SUPPORTED = ['en', 'th', 'ja', 'zh'];
  var HTML_LANG = { en: 'en', th: 'th', ja: 'ja', zh: 'zh-CN' };
  var OG_LOCALE = { en: 'en_US', th: 'th_TH', ja: 'ja_JP', zh: 'zh_CN' };
  var LANG_LABEL = { en: 'EN', th: 'ไทย', ja: '日本語', zh: '中文' };
  var STORE_KEY = 'klaw.site.lang';
  var currentLang = 'en';

  function lookup(dict, key) {
    return key.split('.').reduce(function (obj, part) { return obj && obj[part]; }, dict);
  }

  function setMeta(selector, value) {
    var el = document.querySelector(selector);
    if (el && value) el.setAttribute('content', value);
  }

  function refreshScroll() {
    if (window.ScrollTrigger) {
      window.requestAnimationFrame(function () { window.ScrollTrigger.refresh(); });
    }
  }

  /* ---------------- Language ---------------- */
  var langToggle = document.querySelector('.lang-toggle');
  var langMenu = document.querySelector('.lang-menu');

  function closeLangMenu() {
    if (!langMenu || !langToggle) return;
    langMenu.hidden = true;
    langToggle.setAttribute('aria-expanded', 'false');
  }

  function applyLanguage(lang, persist) {
    if (SUPPORTED.indexOf(lang) === -1) lang = 'en';
    var dict = I18N[lang] || I18N.en;
    var fallback = I18N.en;
    if (!dict) return;
    currentLang = lang;
    doc.lang = HTML_LANG[lang];

    document.querySelectorAll('[data-i18n]').forEach(function (el) {
      var key = el.getAttribute('data-i18n');
      var value = lookup(dict, key);
      if (value == null) value = lookup(fallback, key);
      if (value != null) el.textContent = value;
    });

    document.querySelectorAll('[data-i18n-aria]').forEach(function (el) {
      var key = el.getAttribute('data-i18n-aria');
      var value = lookup(dict, key);
      if (value == null) value = lookup(fallback, key);
      if (value != null) el.setAttribute('aria-label', value);
    });

    document.querySelectorAll('[data-i18n-alt]').forEach(function (el) {
      var key = el.getAttribute('data-i18n-alt');
      var value = lookup(dict, key);
      if (value == null) value = lookup(fallback, key);
      if (value != null) el.setAttribute('alt', value);
    });

    if (dict.meta) {
      document.title = dict.meta.title;
      setMeta('meta[name="description"]', dict.meta.desc);
      setMeta('meta[property="og:title"]', dict.meta.title);
      setMeta('meta[property="og:description"]', dict.meta.desc);
      setMeta('meta[property="og:locale"]', OG_LOCALE[lang]);
      setMeta('meta[name="twitter:title"]', dict.meta.title);
      setMeta('meta[name="twitter:description"]', dict.meta.desc);
    }

    var label = document.querySelector('.lang-current');
    if (label) label.textContent = LANG_LABEL[lang] || 'EN';

    document.querySelectorAll('[data-lang]').forEach(function (btn) {
      var active = btn.getAttribute('data-lang') === lang;
      btn.classList.toggle('is-active', active);
      btn.setAttribute('aria-selected', active ? 'true' : 'false');
      btn.setAttribute('lang', HTML_LANG[btn.getAttribute('data-lang')] || 'en');
    });

    if (persist) {
      try { localStorage.setItem(STORE_KEY, lang); } catch (e) { /* storage can be disabled */ }
    }
    refreshScroll();
  }

  // Wire the language dropdown. First visit always starts in English.
  var stored = null;
  try { stored = localStorage.getItem(STORE_KEY); } catch (e) { /* ignore */ }
  applyLanguage(SUPPORTED.indexOf(stored) !== -1 ? stored : 'en', false);

  if (langToggle && langMenu) {
    langToggle.addEventListener('click', function (e) {
      e.stopPropagation();
      var open = langMenu.hidden;
      langMenu.hidden = !open;
      langToggle.setAttribute('aria-expanded', open ? 'true' : 'false');
      if (open) {
        var active = langMenu.querySelector('[aria-selected="true"]') || langMenu.querySelector('button');
        if (active) active.focus();
      }
    });
    langMenu.querySelectorAll('[data-lang]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        applyLanguage(btn.getAttribute('data-lang'), true);
        closeLangMenu();
        langToggle.focus();
      });
    });
    document.addEventListener('click', function (e) {
      if (!langMenu.hidden && !e.target.closest('.lang-switch')) closeLangMenu();
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && !langMenu.hidden) { closeLangMenu(); langToggle.focus(); }
    });
    langMenu.addEventListener('keydown', function (e) {
      if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return;
      var items = Array.prototype.slice.call(langMenu.querySelectorAll('[data-lang]'));
      var i = items.indexOf(document.activeElement);
      if (i === -1) return;
      e.preventDefault();
      var next = (i + (e.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length;
      items[next].focus();
    });
  }

  /* ---------------- Nav helpers ---------------- */
  var nav = document.querySelector('.site-nav');
  var lastNavH = 0;
  function syncNavHeight() {
    if (!nav) return;
    var h = nav.getBoundingClientRect().height;
    // The CSS never derives the nav's own height from --nav-h, so this cannot
    // feed back into itself; the guard just avoids redundant style writes.
    if (Math.abs(h - lastNavH) < 0.5) return;
    lastNavH = h;
    doc.style.setProperty('--nav-h', Math.round(h) + 'px');
  }
  syncNavHeight();
  if ('ResizeObserver' in window && nav) new ResizeObserver(syncNavHeight).observe(nav);
  window.addEventListener('resize', syncNavHeight, { passive: true });
  window.addEventListener('load', syncNavHeight, { once: true });

  // Scroll-spy: underline the nav link of the section in view.
  var navLinks = Array.prototype.slice.call(document.querySelectorAll('.nav-links a'));
  if ('IntersectionObserver' in window && navLinks.length) {
    var linkFor = {};
    navLinks.forEach(function (a) { linkFor[a.getAttribute('href').slice(1)] = a; });
    var spy = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        var link = linkFor[entry.target.id];
        if (!link) return;
        navLinks.forEach(function (a) { a.classList.toggle('is-active', a === link); });
      });
    }, { rootMargin: '-38% 0px -55% 0px', threshold: 0 });
    Object.keys(linkFor).forEach(function (id) {
      var section = document.getElementById(id);
      if (section) spy.observe(section);
    });
  }

  /* ---------------- Motion ---------------- */
  var reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (reduceMotion) {
    doc.classList.add('motion-reduced');
    doc.classList.remove('js');
    return;
  }

  var gsap = window.gsap;
  var ScrollTrigger = window.ScrollTrigger;
  if (!gsap || !ScrollTrigger) {
    doc.classList.remove('js');
    doc.classList.add('motion-reduced');
    return;
  }

  try {
    gsap.registerPlugin(ScrollTrigger);

    // Live 3D MacBook stages. The static posters remain as graceful fallbacks.
    var model3d = window.Klaw3D || null;
    if (model3d && typeof model3d.init === 'function') {
      model3d.init().catch(function (error) {
        doc.classList.add('model-fallback');
        if (window.console && console.warn) console.warn('Klaw 3D fallback:', error);
      });
    } else {
      doc.classList.add('model-fallback');
    }

    // Hero entrance: quick, soft, finished almost at once.
    var heroTl = gsap.timeline({ defaults: { ease: 'power3.out' } });
    heroTl
      .from('.hero-pill', { autoAlpha: 0, y: 14, duration: 0.5 })
      .from('.hero-title .line', { autoAlpha: 0, y: 34, duration: 0.86, stagger: 0.1 }, '-=0.36')
      .from('.hero-lead', { autoAlpha: 0, y: 17, duration: 0.66 }, '-=0.56')
      .from('.hero-actions', { autoAlpha: 0, y: 15, duration: 0.62 }, '-=0.46')
      .from('.hero-meta', { autoAlpha: 0, y: 11, duration: 0.52 }, '-=0.46')
      .from('.model-hero', { autoAlpha: 0, y: 40, duration: 0.95 }, '-=0.5')
      .from('.hero-scroll', { autoAlpha: 0, y: 9, duration: 0.42 }, '-=0.5');

    // Soft reveals for sections below the 3D story.
    gsap.utils.toArray('[data-reveal]').forEach(function (el) {
      gsap.fromTo(el,
        { y: 30, autoAlpha: 0 },
        {
          y: 0, autoAlpha: 1, duration: 0.85, ease: 'power2.out',
          scrollTrigger: { trigger: el, start: 'top 90%', once: true }
        }
      );
    });

    // Pinned live 3D MacBook: three feature cards, one rotating model.
    var story = document.getElementById('story');
    var pin = story.querySelector('.story-pin');
    var cards = Array.prototype.slice.call(story.querySelectorAll('.feature-card'));
    var steps = Array.prototype.slice.call(story.querySelectorAll('.progress-step'));
    var activeAct = 0;

    function pushStoryProgress(progress) {
      if (model3d && typeof model3d.setStoryProgress === 'function') {
        model3d.setStoryProgress(progress);
      }
    }
    pushStoryProgress(0);

    if (cards.length === 3) {
      function sideSign(card) { return card.getAttribute('data-side') === 'left' ? -1 : 1; }

      gsap.set(cards[0], { autoAlpha: 1, x: 0 });
      gsap.set(cards[1], { autoAlpha: 0, x: sideSign(cards[1]) * 72 });
      gsap.set(cards[2], { autoAlpha: 0, x: sideSign(cards[2]) * 72 });

      function updateAct(progress) {
        var act = progress < 0.3 ? 0 : (progress < 0.65 ? 1 : 2);
        if (act === activeAct) return;
        activeAct = act;
        pin.setAttribute('data-act', String(act));
        steps.forEach(function (step, index) {
          var on = index === act;
          step.classList.toggle('is-active', on);
          if (on) step.setAttribute('aria-current', 'step');
          else step.removeAttribute('aria-current');
        });
      }

      var tl = gsap.timeline({
        defaults: { ease: 'none' },
        scrollTrigger: {
          trigger: story,
          start: 'top top',
          end: function () { return '+=' + Math.round(window.innerHeight * 3.3); },
          pin: pin,
          scrub: 0.75,
          anticipatePin: 1,
          invalidateOnRefresh: true,
          onUpdate: function (self) {
            updateAct(self.progress);
            pushStoryProgress(self.progress);
          },
          onRefresh: function (self) {
            updateAct(self.progress);
            pushStoryProgress(self.progress);
          }
        }
      });

      tl
        .to(cards[0], { autoAlpha: 0, x: sideSign(cards[0]) * 44, duration: 0.27, ease: 'power1.in' }, 0.95)
        .to(cards[1], { autoAlpha: 1, x: 0, duration: 0.3, ease: 'power2.out' }, 1.12)
        .to(cards[1], { autoAlpha: 0, x: sideSign(cards[1]) * 44, duration: 0.27, ease: 'power1.in' }, 2.1)
        .to(cards[2], { autoAlpha: 1, x: 0, duration: 0.3, ease: 'power2.out' }, 2.27)
        .to({}, { duration: 1.0 }, 2.57);

      // Progress steps double as quick navigation through the three acts.
      steps.forEach(function (step) {
        step.addEventListener('click', function () {
          var st = tl.scrollTrigger;
          if (!st) return;
          var fractions = [0.08, 0.46, 0.86];
          var index = parseInt(step.getAttribute('data-step'), 10) || 0;
          var top = st.start + (st.end - st.start) * fractions[index];
          window.scrollTo({ top: top, behavior: 'smooth' });
        });
      });
    }

    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(function () { ScrollTrigger.refresh(); });
    }
    window.addEventListener('load', function () { ScrollTrigger.refresh(); }, { once: true });

    document.querySelectorAll('[data-lang]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        window.setTimeout(function () { ScrollTrigger.refresh(); }, 80);
      });
    });
  } catch (error) {
    // Never leave story text hidden if an animation library fails unexpectedly.
    doc.classList.remove('js');
    doc.classList.add('motion-reduced');
    if (window.console && console.warn) console.warn('Klaw page animation fallback:', error);
  }
})();
