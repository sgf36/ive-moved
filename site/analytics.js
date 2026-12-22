/* Google Analytics 4, consent-gated for UK/EU (PECR + UK GDPR).
 *
 * GA sets cookies and is not strictly necessary, so under PECR it needs the
 * visitor's consent before it runs. Nothing GA-related loads until they accept:
 * Google Consent Mode v2 defaults every storage type to "denied", and only an
 * explicit Accept flips analytics_storage to "granted" and injects the tag.
 * Decline sets no cookies and sends nothing to Google. The choice is remembered
 * in localStorage, so the banner appears once.
 *
 * Same pattern as Easy-Post and Wren. Measurement ID is the only product-
 * specific value. Clarity is left empty until a project is created.
 *
 * Loaded on every page. It draws its own banner — pages need only the one
 * <script> tag.
 */
(function () {
  "use strict";

  var GA_ID = "G-3684Z9BTFB";
  var CLARITY_ID = "";
  var KEY = "ivemoved-analytics-consent";

  var choice = null;
  try { choice = localStorage.getItem(KEY); } catch (e) { /* private mode */ }

  window.dataLayer = window.dataLayer || [];
  function gtag() { dataLayer.push(arguments); }

  gtag("consent", "default", {
    ad_storage: "denied",
    ad_user_data: "denied",
    ad_personalization: "denied",
    analytics_storage: "denied",
  });

  function enableAnalytics() {
    gtag("consent", "update", { analytics_storage: "granted" });
    var s = document.createElement("script");
    s.async = true;
    s.src = "https://www.googletagmanager.com/gtag/js?id=" + GA_ID;
    document.head.appendChild(s);
    gtag("js", new Date());
    gtag("config", GA_ID);
    enableClarity();
    trackConversions();
  }

  function enableClarity() {
    if (!CLARITY_ID || CLARITY_ID === "PLACEHOLDER") return;
    (function (c, l, a, r, i, t, y) {
      c[a] = c[a] || function () { (c[a].q = c[a].q || []).push(arguments); };
      t = l.createElement(r); t.async = 1;
      t.src = "https://www.clarity.ms/tag/" + i;
      y = l.getElementsByTagName(r)[0]; y.parentNode.insertBefore(t, y);
    })(window, document, "clarity", "script", CLARITY_ID);
  }

  function trackConversions() {
    document.addEventListener("click", function (e) {
      var a = e.target.closest ? e.target.closest("a") : null;
      if (!a) return;

      var href = a.getAttribute("href") || "";

      if (href.indexOf("apps.microsoft.com") > -1 || href.indexOf("microsoft.com/store") > -1) {
        gtag("event", "store_click", { store: "microsoft" });
        return;
      }
      if (href.indexOf("apps.apple.com") > -1 || href.indexOf("itunes.apple.com") > -1) {
        gtag("event", "store_click", { store: "apple" });
        return;
      }

      if (/^https?:/i.test(href) && href.indexOf(location.host) === -1) {
        gtag("event", "outbound_click", { link_domain: hostOf(href), link_url: href });
      }
    });
  }

  function hostOf(url) {
    try { return new URL(url).hostname; } catch (e) { return "unknown"; }
  }

  function remember(value) {
    try { localStorage.setItem(KEY, value); } catch (e) { /* private mode */ }
  }

  if (choice === "granted") { enableAnalytics(); return; }
  if (choice === "denied") { return; }

  /* Locale pages put their translated banner text on this script's tag as
   * data-cookie-text / -policy / -accept / -decline / -label. English is the
   * fallback, so a page without them shows exactly what it always did. */
  var TAG = document.currentScript || document.querySelector('script[src*="analytics.js"]');
  function text(name, fallback) {
    var v = TAG && TAG.getAttribute("data-cookie-" + name);
    return v || fallback;
  }

  function showBanner() {
    if (document.getElementById("ivemoved-cookie-bar")) return;

    var bar = document.createElement("div");
    bar.id = "ivemoved-cookie-bar";
    bar.setAttribute("role", "dialog");
    bar.setAttribute("aria-label", text("label", "Cookie choice"));
    bar.style.cssText =
      "position:fixed;left:0;right:0;bottom:0;z-index:9999;background:#161618;" +
      "color:#f3f0ea;padding:1rem 1.25rem;font:400 .92rem/1.5 'Segoe UI',ui-sans-serif,system-ui,sans-serif;" +
      "display:flex;flex-wrap:wrap;gap:.75rem 1.25rem;align-items:center;" +
      "justify-content:center;box-shadow:0 -2px 14px rgba(0,0,0,.45);border-top:1px solid #2c2c31";

    var msg = document.createElement("span");
    msg.style.maxWidth = "46rem";
    var parts = text("text", "This site uses Google Analytics to understand how it is used. " +
      "Nothing loads unless you accept. See the {policy}.").split("{policy}");
    var link = document.createElement("a");
    link.href = "/privacy.html";
    link.style.cssText = "color:#c6a36a;text-decoration:underline";
    link.textContent = text("policy", "privacy policy");
    msg.appendChild(document.createTextNode(parts[0]));
    msg.appendChild(link);
    msg.appendChild(document.createTextNode(parts.slice(1).join("")));

    function button(label, primary) {
      var b = document.createElement("button");
      b.type = "button";
      b.textContent = label;
      b.style.cssText =
        "font:600 .9rem 'Segoe UI',sans-serif;padding:9px 20px;border-radius:2px;cursor:pointer;" +
        (primary
          ? "background:#f3f0ea;color:#09090b;border:1px solid #f3f0ea;"
          : "background:transparent;color:#f3f0ea;border:1px solid #2c2c31;");
      return b;
    }

    var accept = button(text("accept", "Accept"), true);
    var decline = button(text("decline", "Decline"), false);

    accept.addEventListener("click", function () {
      remember("granted");
      enableAnalytics();
      bar.remove();
    });
    decline.addEventListener("click", function () {
      remember("denied");
      bar.remove();
    });

    var actions = document.createElement("span");
    actions.style.cssText = "display:flex;gap:.6rem;flex-wrap:wrap";
    actions.appendChild(accept);
    actions.appendChild(decline);

    bar.appendChild(msg);
    bar.appendChild(actions);
    document.body.appendChild(bar);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", showBanner);
  } else {
    showBanner();
  }
})();
