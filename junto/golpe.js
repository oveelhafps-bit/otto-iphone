"use strict";
(() => {
  var __getOwnPropNames = Object.getOwnPropertyNames;
  var __commonJS = (cb, mod) => function __require() {
    return mod || (0, cb[__getOwnPropNames(cb)[0]])((mod = { exports: {} }).exports, mod), mod.exports;
  };

  // ../src/main/providers.js
  var require_providers = __commonJS({
    "../src/main/providers.js"(exports, module) {
      "use strict";
      var PROVIDERS = [
        { id: "claude", name: "Claude", company: "a Anthropic", sees: true },
        {
          id: "openai",
          name: "ChatGPT",
          company: "a OpenAI",
          sees: true,
          key: /sk-(?:proj|svcacct|service|admin|None)-[\w-]+|sk-[\w-]*T3BlbkFJ[\w-]+/,
          baseURL: "https://api.openai.com/v1",
          models: [{ id: "gpt-6-sol", name: "GPT-6 Sol" }, { id: "gpt-6-luna", name: "GPT-6 Luna" }],
          family: /^gpt-[\d.]+-(?:sol|luna)$/,
          max: { max_completion_tokens: 4096 },
          extra: { reasoning_effort: "none" },
          // sem isto ele recusa as ferramentas
          pages: { keys: "https://platform.openai.com/api-keys", billing: "https://platform.openai.com/settings/organization/billing/overview" }
        },
        {
          id: "gemini",
          name: "Gemini",
          company: "o Google",
          sees: true,
          key: /AIza[\w-]+|\bAQ\.[\w-]+/,
          baseURL: "https://generativelanguage.googleapis.com/v1beta/openai",
          models: [
            { id: "gemini-helium", name: "Gemini Helium" },
            { id: "gemini-4-hydrogen", name: "Gemini 4 Hydrogen" },
            { id: "gemini-flash-latest", name: "Gemini Flash" },
            { id: "gemini-flash-lite-latest", name: "Gemini Flash Lite" }
          ],
          family: /^gemini-[\d.]+-(?:flash|hydrogen|helium)$/,
          max: { max_tokens: 8192 },
          // o pensamento conta aqui
          extra: { reasoning_effort: "low" },
          free: "Grátis com limite por dia.",
          warning: "No plano grátis, o Google pode ler e usar as conversas para melhorar os produtos dele.",
          bills: "Se você ligou a cobrança na sua conta do Google, ele cobra.",
          pages: { keys: "https://aistudio.google.com/apikey", billing: "https://aistudio.google.com/docs/billing" }
        },
        {
          id: "groq",
          name: "Groq",
          company: "a Groq",
          key: /gsk_\w+/,
          baseURL: "https://api.groq.com/openai/v1",
          models: [{ id: "openai/gpt-oss-120b", name: "GPT-OSS 120B" }, { id: "qwen/qwen3.8-27b", name: "Qwen 3.8" }, { id: "openai/gpt-oss-20b", name: "GPT-OSS 20B" }],
          family: /gpt-oss-\d+b$|^qwen\//,
          max: { max_completion_tokens: 2048 },
          // o plano grátis dá 8 mil tokens por minuto, e a resposta pode contar inteira
          extra: { reasoning_effort: "low" },
          history: 8e3,
          free: "Grátis com limite por dia.",
          bills: "Se você passou para o plano pago da Groq, ela cobra.",
          pages: { keys: "https://console.groq.com/keys", billing: "https://console.groq.com/settings/billing/plans" }
        },
        {
          id: "openrouter",
          name: "OpenRouter",
          company: "o OpenRouter",
          sees: true,
          key: /sk-or-[\w-]+/,
          baseURL: "https://openrouter.ai/api/v1",
          list: "/models?supported_parameters=tools",
          models: [{ id: "~openai/gpt-terra-latest", name: "GPT Terra" }, { id: "~openai/gpt-luna-latest", name: "GPT Luna" }],
          // must vai em todo pedido: com o teto em zero, o servidor recusa em vez de cobrar.
          spare: { id: "openrouter/free", name: "modelos grátis", free: true, must: { provider: { max_price: { prompt: "0", completion: "0", request: "0" } } } },
          family: /^openai\/gpt-[\d.]+-(?:terra|luna)$/,
          max: { max_completion_tokens: 4096 },
          extra: { reasoning: { effort: "low" } },
          free: "Tem modelos grátis com limite por dia. Neles, as conversas podem ser usadas para treinar IA.",
          pages: { keys: "https://openrouter.ai/keys", billing: "https://openrouter.ai/credits" }
        },
        {
          id: "deepseek",
          name: "DeepSeek",
          company: "a DeepSeek",
          baseURL: "https://api.deepseek.com",
          models: [{ id: "deepseek-flash", name: "DeepSeek Flash" }, { id: "deepseek-v4-pro", name: "DeepSeek V4 Pro" }],
          family: /^deepseek-(?:v[\d.]+-)?flash/,
          max: { max_tokens: 4096 },
          extra: { thinking: { type: "disabled" } },
          // pensando, ele recusa a conversa que veio de outro
          pages: { keys: "https://platform.deepseek.com/api_keys", billing: "https://platform.deepseek.com/top_up" }
        },
        {
          id: "mistral",
          name: "Mistral",
          company: "a Mistral",
          baseURL: "https://api.mistral.ai/v1",
          models: [{ id: "mistral-large-latest", name: "Mistral Large" }, { id: "mistral-small-latest", name: "Mistral Small" }],
          family: /^mistral-(?:large|medium|small)-/,
          max: { max_tokens: 8192 },
          extra: { reasoning_effort: "low" },
          warning: "A Mistral pode usar as conversas para treinar; dá para desligar isso no site dela.",
          broke: "A conta grátis da Mistral não responde por aqui: ela pede o pagamento ativado no site dela.",
          pages: { keys: "https://console.mistral.ai/api-keys", billing: "https://admin.mistral.ai/organization/billing" }
        },
        {
          id: "xai",
          name: "Grok",
          company: "a xAI",
          sees: true,
          key: /xai-[\w-]+/,
          baseURL: "https://api.x.ai/v1",
          models: [{ id: "grok-4.7", name: "Grok 4.7" }, { id: "grok-4.3", name: "Grok 4.3" }],
          family: /^grok-[\d.]+$/,
          max: { max_completion_tokens: 8192 },
          extra: { reasoning_effort: "low" },
          pages: { keys: "https://console.x.ai", billing: "https://console.x.ai" }
        },
        // O endereço e o modelo dependem do que estiver aberto no PC (local.js).
        { id: "local", name: "IA local", company: "a IA local", max: { max_tokens: 1024 }, history: 4e3 }
      ];
      var provider = (id) => PROVIDERS.find((p) => p.id === id);
      var isShe = (id) => id === "local" || id === "groq";
      var withArticle = ({ id, name }) => `${isShe(id) ? "a" : "o"} ${name}`;
      var freeOnly = ({ spare, family, list, ...rest }, chosen) => ({ ...rest, models: chosen ? [chosen, spare] : [spare] });
      function picked(company, { id, name, gratis = false, quiet = false }) {
        const { spare } = provider(company);
        if (!gratis || !spare) return { id, name };
        return { id, name, gratis, quiet, must: { provider: { ...spare.must.provider, ...quiet && { zdr: true } } } };
      }
      var splitModel = (id) => [id.slice(0, id.indexOf("/")), id.slice(id.indexOf("/") + 1)];
      var isFree = (ai) => ai.id === "local" || Boolean(ai.free && !ai.spare);
      var called = ({ id, name, free }) => free || PROVIDERS.some(({ spare }) => spare?.id === id) ? "um dos modelos grátis" : `o ${name}`;
      var modelOf = (ai, now = Date.now()) => ai.poorUntil > now ? ai.spare : ai.models.find((m) => !(ai.resting.get(m.id) > now)) ?? ai.models[0];
      function canSee(ai) {
        if (!ai.sees) return false;
        const { free, gratis } = modelOf({ resting: /* @__PURE__ */ new Map(), ...ai });
        return !free && !gratis;
      }
      var START = "(?:sk-|gsk_|xai-|AIza|AQ\\.)";
      var INSIDE = new RegExp(`(?<![A-Za-z0-9])(?:${START}[\\w-]{20,}|sk-ant-[\\w-]*\\s+[\\w-]{20,})`);
      var UNMARKED = /(?<![\w-])(?=\w*\d)(?=\w*[a-z])(?=\w*[A-Z])[A-Za-z0-9]{32}(?![\w-])/;
      var ALL = new RegExp(`${START}[\\w-]{8,}`, "g");
      var tidy = (raw) => String(raw ?? "").replace(new RegExp("\\p{Cf}", "gu"), "").replace(/[\u2010-\u2015\u2212\ufe58\ufe63\uff0d]/g, "-").trim();
      function looksLikeKey(text) {
        const whole = tidy(text);
        return INSIDE.test(whole) || UNMARKED.test(whole) || /^[A-Za-z0-9]{32}$/.test(whole) && /\d/.test(whole) && /[a-z]/i.test(whole);
      }
      var withoutKeys = (text) => text.replace(ALL, "chave…");
      module.exports = { PROVIDERS, provider, isShe, withArticle, called, freeOnly, isFree, modelOf, canSee, picked, splitModel, tidy, looksLikeKey, withoutKeys };
    }
  });

  // cerebro/sem-node.js
  var require_sem_node = __commonJS({
    "cerebro/sem-node.js"(exports, module) {
      "use strict";
      var hex = (n) => Array.from({ length: n }, () => Math.floor(Math.random() * 16).toString(16)).join("");
      var never = () => {
        throw new Error("Isto não existe no iPhone.");
      };
      function short(text) {
        let [a, b] = [2166136261, 461845907];
        for (const c of text) {
          a = Math.imul(a ^ c.codePointAt(0), 16777619) >>> 0;
          b = Math.imul(b ^ a, 2246822507) >>> 0;
        }
        return (a.toString(16) + b.toString(16)).padEnd(16, "0");
      }
      var ApiError = class extends Error {
      };
      var Anthropic = class {
      };
      Object.assign(Anthropic, { APIError: class extends ApiError {
      }, APIConnectionError: class extends ApiError {
      }, APIUserAbortError: class extends ApiError {
      }, AnthropicError: ApiError });
      module.exports = {
        default: Anthropic,
        randomUUID: () => `${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}`,
        randomBytes: never,
        createHash: () => ({ update(text) {
          return { digest: () => short(String(text)) };
        } }),
        isDeepStrictEqual: (a, b) => JSON.stringify(a) === JSON.stringify(b),
        join: (...parts) => parts.join("/"),
        basename: (path) => path.split("/").at(-1),
        extname: (path) => /\.[^./]*$/.exec(path)?.[0] ?? "",
        dirname: (path) => path.replace(/\/[^/]*$/, ""),
        sep: "/",
        promises: {},
        readFileSync: never,
        writeFileSync: never
      };
    }
  });

  // ../src/main/myapps/leaving.js
  var require_leaving = __commonJS({
    "../src/main/myapps/leaving.js"(exports, module) {
      "use strict";
      var REAL = /* @__PURE__ */ new Set(["mouseUp", "keyDown", "rawKeyDown", "gestureTap", "touchEnd"]);
      var LONG = 600;
      async function confirmAddress({ dialog, win, title, url }) {
        const long = url.length > LONG;
        const detail = long ? `${url.slice(0, LONG)}…

O endereço é muito comprido (${url.length} letras).` : url;
        const { response } = await dialog.showMessageBox(win, { type: "question", title, message: "Abrir no navegador?", detail, buttons: ["Abrir", "Agora não"], defaultId: long ? 1 : 0, cancelId: 1, noLink: true });
        return response === 0;
      }
      var noCalls = (page) => page.setWebRTCIPHandlingPolicy("disable_non_proxied_udp");
      module.exports = { REAL, confirmAddress, noCalls };
    }
  });

  // ../src/main/myapps/site.js
  var require_site = __commonJS({
    "../src/main/myapps/site.js"(exports, module) {
      "use strict";
      var path = require_sem_node();
      var { REAL, confirmAddress, noCalls } = require_leaving();
      var BASE = "https://oveelhafps-bit.github.io/";
      var SITES = {
        janta: { name: "A Janta", folder: "janta/" },
        golpe: { name: "O É golpe?", folder: "e-golpe/" },
        // O É golpe? que lê a foto da tela (sight.js). Tem uma sessão só dele, porque lê sem rede e as outras janelas precisam dela.
        olho: { name: "O É golpe?", folder: "e-golpe/", alone: true }
      };
      var LOAD_MS = 15e3;
      var ASK_MS = 12e3;
      var IDLE_MS = 5 * 6e4;
      var CLOSED = "127.0.0.1:9";
      var STEP_MS = 120;
      var CLICK_MS = 3e3;
      var VIEW = { width: 480, height: 860 };
      var HANDOVER = "e-golpe-recebido";
      var WHY = {
        offline: (name) => `${name} não abriu. Confira a internet e tente de novo.`,
        down: (name) => `${name} está fora do ar. Tente de novo mais tarde.`,
        slow: (name) => `${name} não respondeu. Tente de novo ou abra o site.`,
        changed: (name) => `${name} mudou por dentro e ainda não entendo a resposta. Abra o site.`
      };
      var SiteError = class extends Error {
        constructor(kind, name, url) {
          super(WHY[kind](name));
          Object.assign(this, { kind, url });
        }
      };
      function words(value, max) {
        if (typeof value !== "string") throw new TypeError("esperava um texto");
        const line = value.replace(new RegExp("\\p{Cf}", "gu"), "").replace(/[\s\p{Cc}]+/gu, " ").trim();
        if (!line) throw new TypeError("veio um texto vazio");
        const letters = [...line];
        return letters.length > max ? `${letters.slice(0, max - 1).join("").trimEnd()}…` : line;
      }
      function handOver({ name, text, image }) {
        if (!location.search.includes("recebido")) return;
        let kept = image ? { imagem: new Response(Uint8Array.fromBase64(image), { headers: { "Content-Type": "image/png" } }) } : { texto: new Response(text) };
        const { open, has, delete: remove } = CacheStorage.prototype;
        const box = { match: async (key) => kept?.[key]?.clone() };
        caches.open = async (which) => which === name ? box : open.call(caches, which);
        caches.has = async (which) => which === name ? Boolean(kept) : has.call(caches, which);
        caches.delete = async (which) => {
          if (which !== name) return remove.call(caches, which);
          kept = null;
          return true;
        };
      }
      async function wasTaken(name) {
        for (let i = 0; i < 20; i++) {
          if (!await caches.has(name)) return true;
          await new Promise((r) => setTimeout(r, 100));
        }
        return false;
      }
      var newVersion = () => new Promise((resolve) => {
        const worker = navigator.serviceWorker;
        if (worker?.controller) worker.addEventListener("controllerchange", () => resolve(true), { once: true });
      });
      var reachable = (url) => fetch(url, { cache: "no-store" }).then(() => true, () => false);
      var call = (fn, input) => `(${fn})(${JSON.stringify(input)})`;
      function createSites({ BrowserWindow, session, shell, screen, dialog, base = BASE, now = Date.now }) {
        const windows = /* @__PURE__ */ new Set();
        const hidden = /* @__PURE__ */ new Map();
        const views = /* @__PURE__ */ new Map();
        const sessions = /* @__PURE__ */ new Map();
        const sealed = /* @__PURE__ */ new Set();
        let turn = Promise.resolve();
        const address = (id, rest = "") => base + SITES[id].folder + rest;
        const neighbour = (id) => address(id === "janta" ? "golpe" : "janta");
        const failure = (kind, id) => new SiteError(kind, SITES[id].name, address(id));
        const ours = (url) => Object.keys(SITES).some((id) => url.startsWith(address(id)));
        const seen = /* @__PURE__ */ new Map();
        const fresh = (view) => now() - view.clicked <= CLICK_MS;
        function partition(id) {
          const { alone } = SITES[id];
          const name = alone ? `persist:meus-apps-${id}` : "persist:meus-apps";
          if (sessions.has(name)) return sessions.get(name);
          const ses = session.fromPartition(name);
          sessions.set(name, ses);
          ses.setSpellCheckerEnabled(false);
          ses.setSpellCheckerLanguages([]);
          const allowed = (page, permission) => {
            const view = seen.get(page);
            if (!view) return false;
            if (permission === "clipboard-sanitized-write") return true;
            if (permission !== "clipboard-read" || !fresh(view)) return false;
            view.holds = true;
            return true;
          };
          ses.setPermissionRequestHandler((page, permission, answer) => answer(allowed(page, permission)));
          ses.setPermissionCheckHandler(allowed);
          ses.setDevicePermissionHandler(() => false);
          ses.on("will-download", (event) => event.preventDefault());
          ses.webRequest.onBeforeRequest({ urls: ["http://*/*", "https://*/*", "ws://*/*", "wss://*/*"] }, ({ method, url }, answer) => answer({ cancel: alone && sealed.has(id) || method !== "GET" || !ours(url) }));
          return ses;
        }
        async function route(id) {
          const { hostname } = new URL(base);
          const way = await session.defaultSession.resolveProxy(base).catch(() => "DIRECT");
          if (/^DIRECT\b/.test(way)) return partition(id).setProxy({ mode: "fixed_servers", proxyRules: CLOSED, proxyBypassRules: `${hostname};<-loopback>` });
          const script = `function FindProxyForURL(url, host) { return host === ${JSON.stringify(hostname)} ? ${JSON.stringify(way)} : 'PROXY ${CLOSED}'; }`;
          return partition(id).setProxy({ mode: "pac_script", pacScript: `data:application/x-ns-proxy-autoconfig;base64,${Buffer.from(script).toString("base64")}` });
        }
        async function seal(id) {
          if (!SITES[id].alone) throw new Error("as outras janelas do site também ficariam sem rede");
          sealed.add(id);
          await partition(id).setProxy({ mode: "fixed_servers", proxyRules: CLOSED, proxyBypassRules: "<-loopback>" });
          await partition(id).closeAllConnections();
        }
        function create(id, options, leave) {
          const win = new BrowserWindow({
            show: false,
            ...options,
            webPreferences: { session: partition(id), sandbox: true, contextIsolation: true, nodeIntegration: false, spellcheck: false, ...SITES[id].alone && { backgroundThrottling: false } }
          });
          windows.add(win);
          win.once("closed", () => windows.delete(win));
          const page = win.webContents;
          noCalls(page);
          const stay = (event) => {
            if (event.url.startsWith(address(id))) return;
            event.preventDefault();
            leave(event.url);
          };
          page.on("will-navigate", stay);
          page.on("will-redirect", stay);
          page.on("will-prevent-unload", (event) => event.preventDefault());
          page.setWindowOpenHandler(({ url }) => {
            leave(url);
            return { action: "deny" };
          });
          return win;
        }
        function within(ms, id, win, work) {
          const page = win.webContents;
          return new Promise((resolve, reject) => {
            const stop = () => reject(failure("slow", id));
            const timer = setTimeout(stop, ms);
            page.once("render-process-gone", stop);
            win.once("closed", stop);
            work.then(resolve, reject).finally(() => {
              clearTimeout(timer);
              page.off("render-process-gone", stop);
              win.off("closed", stop);
            });
          });
        }
        const load = (id, win, rest) => within(
          LOAD_MS,
          id,
          win,
          new Promise((resolve, reject) => {
            const page = win.webContents;
            page.once("did-navigate", (_event, _url, status) => {
              if (status >= 400) reject(failure("down", id));
              else page.once("dom-ready", resolve);
            });
            route(id).then(() => win.loadURL(address(id, rest))).catch(() => reject(failure("offline", id)));
          })
        );
        const run = (win, fn, input) => win.webContents.mainFrame.executeJavaScript(call(fn, input));
        function drop(id, room) {
          clearTimeout(room.idle);
          if (hidden.get(id) === room) hidden.delete(id);
          if (!room.win.isDestroyed()) room.win.destroy();
        }
        function enter(id) {
          let room = hidden.get(id);
          if (!room) {
            sealed.delete(id);
            const win = create(id, { skipTaskbar: true, focusable: false, paintWhenInitiallyHidden: false }, () => {
            });
            win.webContents.setAudioMuted(true);
            room = { win, guests: 0, idle: null, old: false, ready: load(id, win, "?sem3d") };
            hidden.set(id, room);
            const lost = () => drop(id, room);
            win.once("closed", lost);
            win.webContents.once("render-process-gone", lost);
            const renew = (yes) => {
              room.old = yes === true;
              if (room.old && !room.guests) drop(id, room);
            };
            room.ready.then(() => run(win, newVersion)).then(renew, () => {
            });
          }
          clearTimeout(room.idle);
          room.guests++;
          return room;
        }
        const explain = async (id, win) => sealed.has(id) ? failure("changed", id) : within(ASK_MS, id, win, run(win, reachable, neighbour(id))).then(
          (online) => failure(online === false ? "offline" : "changed", id),
          (err) => err instanceof SiteError ? err : failure("changed", id)
        );
        async function ask(id, fn, input, read2, { ms = ASK_MS, step = null, onStep = null } = {}) {
          const room = enter(id);
          const peek = async () => onStep(await run(room.win, step));
          let watch = null;
          try {
            await room.ready;
            if (step) watch = setInterval(() => peek().catch(() => {
            }), STEP_MS);
            return read2(await within(ms, id, room.win, run(room.win, fn, input)));
          } catch (err) {
            const why = err instanceof SiteError ? err : await explain(id, room.win);
            drop(id, room);
            throw why;
          } finally {
            clearInterval(watch);
            room.guests--;
            if (!room.guests && room.old) drop(id, room);
            else if (!room.guests && hidden.get(id) === room) room.idle = setTimeout(drop, IDLE_MS, id, room);
          }
        }
        function place() {
          const { workArea } = screen.getDisplayNearestPoint(screen.getCursorScreenPoint());
          const width = Math.min(VIEW.width, workArea.width);
          const height = Math.min(VIEW.height, workArea.height);
          return { width, height, x: Math.round(workArea.x + (workArea.width - width) / 2), y: Math.round(workArea.y + (workArea.height - height) / 2) };
        }
        async function deliver({ webContents: page }, { text, image }) {
          await page.loadURL("about:blank");
          const source = call(handOver, { name: HANDOVER, text, image: image && Buffer.from(image).toString("base64") });
          page.debugger.attach("1.3");
          await page.debugger.sendCommand("Page.enable");
          await page.debugger.sendCommand("Page.addScriptToEvaluateOnNewDocument", { source });
        }
        async function present(id, { path: rest = "", given = null, act = null }) {
          const old = views.get(id);
          const icon = path.join(__dirname, "../../../assets/otto.ico");
          const view = { clicked: -Infinity, holds: Boolean(given) };
          const win = create(id, { ...old?.getNormalBounds() ?? place(), minWidth: 340, minHeight: 480, icon }, async (url) => {
            if (!/^https:\/\//.test(url) || !win.isFocused() || !fresh(view)) return;
            view.clicked = -Infinity;
            if (!view.holds || await confirmAddress({ dialog, win, title: SITES[id].name.slice(2), url })) shell.openExternal(url);
          });
          const page = win.webContents;
          seen.set(page, view);
          win.once("closed", () => seen.delete(page));
          page.on("input-event", (_event, { type }) => {
            if (!REAL.has(type)) return;
            view.clicked = now();
            if (/key/i.test(type)) view.holds = true;
          });
          try {
            if (given) await within(LOAD_MS, id, win, deliver(win, given));
            await load(id, win, given ? "?recebido" : rest);
            if (given) {
              page.debugger.detach();
              page.navigationHistory.removeEntryAtIndex(0);
              if (!await within(ASK_MS, id, win, run(win, wasTaken, HANDOVER))) throw failure("changed", id);
            }
          } catch (err) {
            if (!win.isDestroyed()) win.destroy();
            throw err instanceof SiteError ? err : failure("changed", id);
          }
          views.set(id, win);
          win.once("closed", () => views.get(id) === win && views.delete(id));
          win.show();
          win.focus();
          if (old && !old.isDestroyed()) old.destroy();
          if (act) run(win, act).catch(() => {
          });
        }
        return {
          ask,
          seal,
          // Um de cada vez: de dois pedidos seguidos, fica na tela o último.
          show(id, options = {}) {
            const mine = turn.then(() => present(id, options));
            turn = mine.catch(() => {
            });
            return mine;
          },
          browse: (id, rest = "") => shell.openExternal(address(id, rest)),
          windows: () => [...windows],
          close() {
            for (const win of windows) win.destroy();
          }
        };
      }
      module.exports = { createSites, SiteError, words };
    }
  });

  // ../src/main/myapps/scam.js
  var require_scam = __commonJS({
    "../src/main/myapps/scam.js"(exports, module) {
      "use strict";
      var { looksLikeKey } = require_providers();
      var { words } = require_site();
      var LEVELS = ["alto", "medio", "baixo", "confere"];
      var KINDS = ["mensagem", "link", "boleto", "pix"];
      var HEADINGS = { alto: "O que entregou", medio: "O que está estranho" };
      var ENDS = [...LEVELS, "siga"];
      var MAX_TEXT = 2e4;
      var MAX_IMAGE = 30 * 1024 * 1024;
      var LISTS_MS2 = 8e3;
      async function judge2({ text, wait }, pack3) {
        const file = (name) => import(new URL(name, document.baseURI).href);
        const [motor, answer, doubts] = await Promise.all([file("js/motor.js"), file("js/resposta.js"), file("js/duvidas.js").catch(() => null)]);
        if (motor.precisaDeListas(text)) await Promise.race([motor.abreListas(), new Promise((r) => setTimeout(r, wait))]);
        return { ...pack3(motor.analisa(text), { motor, answer, doubts }), listed: !motor.precisaDeListas(text) };
      }
      function pack2(r, { motor, answer, doubts }) {
        const day = (date) => date.toLocaleDateString("pt-BR");
        const { pix, boleto } = r;
        const facts = [];
        if (pix && !pix.quebrado) facts.push(["Quem recebe", pix.nome || "sem nome"], ["Valor", pix.valor != null && motor.reais(pix.valor)], ["Cidade", pix.cidade]);
        if (boleto) facts.push(boleto.tipo === "banco" ? ["Banco", boleto.banco || `banco ${boleto.codigo}`] : ["Conta de", boleto.segmento], ["Valor", boleto.valor && motor.reais(boleto.valor)], ["Vencimento", boleto.vence && day(boleto.vence)]);
        const told = (signs) => signs.map((s) => [s.titulo, s.porque]);
        const end = (v) => {
          const x = { ...r, t: void 0, s: void 0, passos: void 0, motivo: void 0, ...v, sinais: v.sinais ? [...v.sinais, ...r.sinais.filter((s) => s.i != null)] : [] };
          return { level: x.nivel, verdict: answer.titulo(x), reasons: told(x.sinais), steps: x.passos ?? [] };
        };
        const ask = (d) => ({ ask: d.q, choices: d.op.map(([label, , v]) => [label, v.q ? ask(v) : end(v)]) });
        const doubt = r.nivel === "medio" ? doubts?.duvidaDe?.(r) : null;
        return {
          doubt: doubt ? ask(doubt) : null,
          kind: r.tipo,
          level: r.nivel,
          verdict: answer.titulo(r),
          reasons: told(r.sinais),
          facts: facts.filter(([, value]) => value)
        };
      }
      var askMotor = `(input) => (${judge2})(input, ${pack2})`;
      var askWhatHappened = async () => (await import(new URL("js/socorro.js", document.baseURI).href)).escolheCaso() && null;
      var oneOf = (values, value) => {
        if (!values.includes(value)) throw new TypeError("veio uma opção desconhecida");
        return value;
      };
      var first = (value, max) => {
        if (!Array.isArray(value)) throw new TypeError("veio incompleto");
        return value.slice(0, max);
      };
      var readReasons = (reasons) => [...new Map(first(reasons, 20))].slice(0, 3).map(([title, why]) => ({ title: words(title, 120), why: words(why, 400) }));
      function readDoubt(doubt, deep = 0) {
        if (!doubt) return null;
        if (deep > 3 || !Array.isArray(doubt.choices) || doubt.choices.length < 2) throw new TypeError("veio uma pergunta torta");
        const then = (x) => x.choices ? readDoubt(x, deep + 1) : { level: oneOf(ENDS, x.level), title: words(x.verdict[0], 120), line: words(x.verdict[1], 300), reasons: readReasons(x.reasons), steps: first(x.steps, 4).map((step) => words(step, 200)) };
        return { ask: words(doubt.ask, 120), choices: doubt.choices.slice(0, 7).map(([label, x]) => ({ label: words(label, 50), then: then(x) })) };
      }
      function read2(answer) {
        const { verdict, reasons, facts, listed } = answer;
        if (![verdict, reasons, facts].every(Array.isArray) || typeof listed !== "boolean") throw new TypeError("veio incompleto");
        const level = oneOf(LEVELS, answer.level);
        return {
          kind: oneOf(KINDS, answer.kind),
          level,
          title: words(verdict[0], 120),
          line: words(verdict[1], 300),
          heading: HEADINGS[level] ?? "Só um detalhe",
          reasons: readReasons(reasons),
          doubt: readDoubt(answer.doubt),
          facts: facts.slice(0, 4).map(([label, value]) => ({ label: words(label, 30), value: words(value, 80) })),
          listed
        };
      }
      var CODES = /\bhttps?:\/\/\S+|[a-z0-9-]+\.[a-z]{2,}\/\S+|000201[\s\S]*?6304[0-9a-f]{4}/gi;
      function prepare2(raw) {
        const text = String(raw ?? "").trim();
        if (!text) throw new Error("Não achei texto para conferir.");
        if (looksLikeKey(text.replace(CODES, " "))) throw new Error("Isso parece uma chave secreta, então não li.");
        return text.slice(0, MAX_TEXT);
      }
      function createScam(sites) {
        return {
          async check(raw) {
            const text = prepare2(raw);
            const { listed, ...verdict } = await sites.ask("golpe", askMotor, { text, wait: LISTS_MS2 }, read2);
            const cut = String(raw).trim().length > MAX_TEXT;
            const note = !listed ? "A lista de sites denunciados não abriu. Confira de novo daqui a pouco." : cut ? "O texto é muito grande, então li só o começo." : null;
            return { ...verdict, note };
          },
          async show({ text, image }) {
            if (!image) return sites.show("golpe", { given: { text: prepare2(text) } });
            if (image.length > MAX_IMAGE) throw new Error("Esse print é grande demais. Copie só a parte da mensagem.");
            return sites.show("golpe", { given: { image } });
          },
          help: () => sites.show("golpe", { path: "#cai", act: askWhatHappened }),
          open: () => sites.show("golpe")
        };
      }
      module.exports = { createScam, judge: judge2, pack: pack2, read: read2, prepare: prepare2, LISTS_MS: LISTS_MS2 };
    }
  });

  // cerebro/golpe.js
  var { judge, pack, read, prepare, LISTS_MS } = require_scam();
  globalThis.ottoGolpe = async (raw) => {
    let text;
    try {
      text = prepare(raw);
    } catch (err) {
      return JSON.stringify({ error: err.message });
    }
    try {
      const { listed, ...verdict } = read(await judge({ text, wait: LISTS_MS }, pack));
      return JSON.stringify({ ...verdict, note: listed ? null : "A lista de sites denunciados não abriu. Confira de novo daqui a pouco." });
    } catch (err) {
      console.error(err);
      return JSON.stringify({ error: "O É golpe? mudou por dentro ou não respondeu. Tente de novo daqui a pouco." });
    }
  };
})();
