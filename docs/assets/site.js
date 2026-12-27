/* Klaw Koke Edition — landing page interactions */
(function () {
  'use strict';

  var doc = document.documentElement;
  var I18N = window.KLAW_I18N || {};
  var SUPPORTED = ['en', 'th', 'ja', 'zh'];
  var HTML_LANG = { en: 'en', th: 'th', ja: 'ja', zh: 'zh-CN' };
  var OG_LOCALE = { en: 'en_US', th: 'th_TH', ja: 'ja_JP', zh: 'zh_CN' };
  var currentLang = 'en';
  var STORE_KEY = 'klaw.site.lang';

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

    if (dict.meta) {
      document.title = dict.meta.title;
      setMeta('meta[name="description"]', dict.meta.desc);
      setMeta('meta[property="og:title"]', dict.meta.title);
      setMeta('meta[property="og:description"]', dict.meta.desc);
      setMeta('meta[property="og:locale"]', OG_LOCALE[lang]);
      setMeta('meta[name="twitter:title"]', dict.meta.title);
      setMeta('meta[name="twitter:description"]', dict.meta.desc);
    }

    document.querySelectorAll('[data-lang]').forEach(function (btn) {
      var active = btn.getAttribute('data-lang') === lang;
      btn.classList.toggle('is-active', active);
      btn.setAttribute('aria-pressed', active ? 'true' : 'false');
    });

    if (persist) {
      try { localStorage.setItem(STORE_KEY, lang); } catch (e) { /* storage can be disabled */ }
    }
    refreshScroll();
  }

  // Wire the language switcher. First visit always starts in English.
  var stored = null;
  try { stored = localStorage.getItem(STORE_KEY); } catch (e) { /* ignore */ }
  applyLanguage(SUPPORTED.indexOf(stored) !== -1 ? stored : 'en', false);
  document.querySelectorAll('[data-lang]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      applyLanguage(btn.getAttribute('data-lang'), true);
    });
  });

  // Keep the nav height available to CSS so the pinned scene clears the header.
  var nav = document.querySelector('.site-nav');
  function syncNavHeight() {
    if (nav) doc.style.setProperty('--nav-h', nav.offsetHeight + 'px');
  }
  syncNavHeight();
  if ('ResizeObserver' in window && nav) new ResizeObserver(syncNavHeight).observe(nav);
  window.addEventListener('resize', syncNavHeight, { passive: true });

  // Deterministic decorative bars for wave displays.
  function decorateBars(el, index) {
    var count = parseInt(el.getAttribute('data-bars'), 10) || 18;
    var isTiny = el.classList.contains('voice-wave');
    var frag = document.createDocumentFragment();
    for (var i = 0; i < count; i++) {
      var bar = document.createElement('i');
      var p = i / Math.max(count - 1, 1);
      var shape = isTiny ? 1 : (0.45 + 0.55 * Math.sin(Math.PI * p));
      var wave = (Math.sin(i * 1.71 + index * 0.83) + 1) / 2;
      var shimmer = (Math.cos(i * 2.39 + index * 1.17) + 1) / 2;
      var h = 17 + (wave * 52 + shimmer * 23) * shape;
      bar.style.height = Math.max(12, Math.min(100, Math.round(h))) + '%';
      frag.appendChild(bar);
    }
    el.appendChild(frag);
  }
  document.querySelectorAll('[data-bars]').forEach(decorateBars);

  // Draw the MacBook keyboard deck (purely decorative).
  var keyRows = [14, 14, 14, 14];
  var bottomRow = [2, 1, 5, 1, 1, 2, 2];
  document.querySelectorAll('.mac-keys').forEach(function (deck) {
    var frag = document.createDocumentFragment();
    keyRows.forEach(function (count) {
      for (var i = 0; i < count; i++) frag.appendChild(document.createElement('i'));
    });
    bottomRow.forEach(function (span) {
      var key = document.createElement('i');
      key.style.gridColumn = 'span ' + span;
      frag.appendChild(key);
    });
    deck.appendChild(frag);
  });

  function updateRestingMocks() {
    syncNavHeight();
  }

  var reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (reduceMotion) {
    doc.classList.add('motion-reduced');
    updateRestingMocks();
    return;
  }

  var gsap = window.gsap;
  var ScrollTrigger = window.ScrollTrigger;
  if (!gsap || !ScrollTrigger) {
    doc.classList.remove('js');
    doc.classList.add('motion-reduced');
    updateRestingMocks();
    return;
  }

  try {
    gsap.registerPlugin(ScrollTrigger);

    // Hero appears immediately with a short, finished-by-default entrance.
    var heroTl = gsap.timeline({ defaults: { ease: 'power3.out' } });
    heroTl
      .from('.hero-pill', { autoAlpha: 0, y: 14, duration: 0.5 })
      .from('.hero-title .line', { autoAlpha: 0, y: 32, duration: 0.82, stagger: 0.1 }, '-=0.36')
      .from('.hero-lead', { autoAlpha: 0, y: 17, duration: 0.66 }, '-=0.52')
      .from('.hero-actions', { autoAlpha: 0, y: 15, duration: 0.62 }, '-=0.44')
      .from('.hero-meta', { autoAlpha: 0, y: 11, duration: 0.52 }, '-=0.46')
      .from('.hero-mac', { autoAlpha: 0, y: 42, scale: 0.972, duration: 1.02 }, '-=0.52')
      .from('.hero-scroll', { autoAlpha: 0, y: 9, duration: 0.42 }, '-=0.55');

    // Soft reveals for sections below the pinned story.
    gsap.utils.toArray('[data-reveal]').forEach(function (el) {
      gsap.fromTo(el,
        { y: 28, autoAlpha: 0 },
        {
          y: 0, autoAlpha: 1, duration: 0.82, ease: 'power2.out',
          scrollTrigger: { trigger: el, start: 'top 88%', once: true }
        }
      );
    });

    // Pinned MacBook: 3 screens + 3 descriptions over one scrubbed timeline.
    var story = document.getElementById('story');
    var pin = story.querySelector('.story-pin');
    var cards = Array.prototype.slice.call(story.querySelectorAll('.feature-card'));
    var slides = Array.prototype.slice.call(story.querySelectorAll('.story-mac .screen-slide'));
    var steps = Array.prototype.slice.call(story.querySelectorAll('.progress-step'));
    var mac = story.querySelector('.story-mac');
    var screen = story.querySelector('.story-mac .mac-screen');
    var activeAct = 0;

    if (cards.length === 3 && slides.length === 3) {
      function sideSign(card) { return card.getAttribute('data-side') === 'left' ? -1 : 1; }

      gsap.set(cards[0], { autoAlpha: 1, x: 0 });
      gsap.set(cards[1], { autoAlpha: 0, x: sideSign(cards[1]) * 112 });
      gsap.set(cards[2], { autoAlpha: 0, x: sideSign(cards[2]) * 112 });
      gsap.set(slides[0], { autoAlpha: 1, yPercent: 0, scale: 1, filter: 'blur(0px)' });
      gsap.set(slides[1], { autoAlpha: 0, yPercent: 5, scale: 1.035, filter: 'blur(10px)' });
      gsap.set(slides[2], { autoAlpha: 0, yPercent: 5, scale: 1.035, filter: 'blur(10px)' });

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
          end: function () { return '+=' + Math.round(window.innerHeight * 3.35); },
          pin: pin,
          scrub: 0.75,
          anticipatePin: 1,
          invalidateOnRefresh: true,
          onUpdate: function (self) { updateAct(self.progress); },
          onRefresh: function (self) { updateAct(self.progress); }
        }
      });

      // Slight zoom into the screen while the three acts unfold.
      tl.to(screen, { scale: 1.035, duration: 3.6 }, 0)
        .to(mac, { scale: 1.018, duration: 3.6 }, 0)

        // Act 1 -> Act 2
        .to(cards[0], { autoAlpha: 0, x: sideSign(cards[0]) * 54, duration: 0.27, ease: 'power1.in' }, 0.95)
        .to(slides[0], { autoAlpha: 0, yPercent: -4, scale: 1.045, filter: 'blur(10px)', duration: 0.27, ease: 'power1.in' }, 0.95)
        .to(cards[1], { autoAlpha: 1, x: 0, duration: 0.3, ease: 'power2.out' }, 1.12)
        .to(slides[1], { autoAlpha: 1, yPercent: 0, scale: 1, filter: 'blur(0px)', duration: 0.3, ease: 'power2.out' }, 1.12)

        // Act 2 -> Act 3
        .to(cards[1], { autoAlpha: 0, x: sideSign(cards[1]) * 54, duration: 0.27, ease: 'power1.in' }, 2.15)
        .to(slides[1], { autoAlpha: 0, yPercent: -4, scale: 1.045, filter: 'blur(10px)', duration: 0.27, ease: 'power1.in' }, 2.15)
        .to(cards[2], { autoAlpha: 1, x: 0, duration: 0.3, ease: 'power2.out' }, 2.32)
        .to(slides[2], { autoAlpha: 1, yPercent: 0, scale: 1, filter: 'blur(0px)', duration: 0.3, ease: 'power2.out' }, 2.32)

        // Hold the final state until the pin releases.
        .to({}, { duration: 0.98 }, 2.62);

      // Progress steps double as quick navigation through the three acts.
      steps.forEach(function (step) {
        step.addEventListener('click', function () {
          var st = tl.scrollTrigger;
          if (!st) return;
          var fractions = [0.09, 0.46, 0.87];
          var index = parseInt(step.getAttribute('data-step'), 10) || 0;
          var top = st.start + (st.end - st.start) * fractions[index];
          window.scrollTo({ top: top, behavior: 'smooth' });
        });
      });
    }

    // Fonts and late layout can change card heights: recalculate trigger positions.
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(function () { ScrollTrigger.refresh(); });
    }
    window.addEventListener('load', function () { ScrollTrigger.refresh(); }, { once: true });

    // Re-check after a language switch changes the height of translated copy.
    document.querySelectorAll('[data-lang]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        window.setTimeout(function () {
          ScrollTrigger.refresh();
          updateRestingMocks();
        }, 60);
      });
    });
  } catch (error) {
    // Never leave story text hidden if an animation library fails unexpectedly.
    doc.classList.remove('js');
    doc.classList.add('motion-reduced');
    updateRestingMocks();
    if (window.console && console.warn) console.warn('Klaw page animation fallback:', error);
  }
})();
