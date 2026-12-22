"""Translate site/i18n/ui.en.json into site/i18n/ui.json for every listing locale.

Uses MyMemory batch translate. Resumes from ui.json. Never publish this script.
Brand name I've Moved and the UK address stay English.
"""
from __future__ import annotations

import json
import time
from pathlib import Path

from deep_translator import MyMemoryTranslator

HERE = Path(__file__).resolve().parent
EN = json.loads((HERE / "ui.en.json").read_text(encoding="utf-8"))
META = json.loads((HERE / "locale_meta.json").read_text(encoding="utf-8"))
OUT = HERE / "ui.json"

KEEP_EN = {
    "nav_publisher",
    "fact_address_value",
    "fact_structure_value",
    "fact_dpa_value",
    "footer_line",
}

# Curated chrome for major locales (status + nav). Remaining keys fall to MT or EN.
OVERRIDES: dict[str, dict[str, str]] = {
    "es": {
        "nav_privacy": "Privacidad", "nav_terms": "Términos", "nav_contact": "Contacto",
        "lang_label": "Idioma", "section_get": "Obtener la app", "section_shots": "Dentro de la app",
        "section_who": "Quién publica esto", "status_checking": "Comprobando listados…",
        "status_listed": "Disponible", "status_coming": "Próximamente",
        "status_not_listed": "Aún no listada", "status_version": "Versión {version}",
        "status_error": "No se pudo comprobar ahora", "store_apple": "App Store (iPad)",
        "store_mac": "Mac App Store", "store_microsoft": "Microsoft Store",
        "store_play": "Google Play", "shot_start": "Empieza un traslado con las direcciones antigua y nueva.",
        "shot_setup": "Configura bandejas e importa inicios de sesión guardados.",
        "shot_run": "Sigue los pasos de cambio de correo en una ejecución guiada.",
        "shot_people": "Redacta avisos para informar del nuevo correo.",
        "badge_appstore": "Descargar en el App Store", "badge_mac": "Descargar en el Mac App Store",
        "badge_microsoft": "Consíguelo en Microsoft", "badge_play": "Disponible en Google Play",
        "fact_trading": "Nombre comercial", "fact_structure": "Estructura",
        "fact_address": "Domicilio social", "fact_dpa": "Protección de datos",
        "fact_contact": "Contacto", "footer_also": "También",
        "platforms_note": "Windows, Mac, iPad y Android (no iPhone). Ver el inventario es gratis. Una ejecución guiada de pago cubre una dirección antigua durante noventa días. El correo y las contraseñas permanecen en su dispositivo.",
        "shot_setup": "Trae inicios de sesión guardados, conecta ambas bandejas y lee el correo una vez.",
        "shot_people": "Redacta avisos para informar del nuevo correo después de aprobar cada mensaje.",
        "lang_offer": "Esta página también está disponible en {language}.",
        "lang_switch": "Ver en {language}", "lang_stay": "Quedarse en esta página",
    },
    "fr": {
        "nav_privacy": "Confidentialité", "nav_terms": "Conditions", "nav_contact": "Contact",
        "lang_label": "Langue", "section_get": "Obtenir l’app", "section_shots": "Dans l’app",
        "section_who": "Qui publie ceci", "status_checking": "Vérification des boutiques…",
        "status_listed": "Disponible", "status_coming": "Bientôt",
        "status_not_listed": "Pas encore listée", "status_version": "Version {version}",
        "status_error": "Vérification impossible pour le moment",
        "shot_start": "Démarrez un déménagement avec les anciennes et nouvelles adresses.",
        "shot_setup": "Configurez les boîtes et importez les identifiants enregistrés.",
        "shot_run": "Parcourez les pages de changement d’e-mail dans une exécution guidée.",
        "shot_people": "Rédigez des avis pour informer du nouvel e-mail.",
        "badge_appstore": "Télécharger dans l’App Store", "badge_mac": "Télécharger dans le Mac App Store",
        "badge_microsoft": "Obtenir sur Microsoft", "badge_play": "Disponible sur Google Play",
        "fact_trading": "Nom commercial", "fact_structure": "Structure",
        "fact_address": "Adresse enregistrée", "fact_dpa": "Protection des données",
        "fact_contact": "Contact", "footer_also": "Aussi",
        "platforms_note": "Windows, Mac, iPad et Android (pas iPhone). Voir l’inventaire est gratuit. Une exécution guidée payante couvre une ancienne adresse pendant quatre-vingt-dix jours. Le courrier et les mots de passe restent sur votre appareil.",
        "shot_setup": "Importez les identifiants enregistrés, connectez les deux boîtes, puis lisez le courrier une fois.",
        "shot_people": "Rédigez des avis pour informer du nouvel e-mail après avoir approuvé chaque message.",
        "lang_offer": "Cette page est aussi disponible en {language}.",
        "lang_switch": "Voir en {language}", "lang_stay": "Rester sur cette page",
    },
    "de": {
        "nav_privacy": "Datenschutz", "nav_terms": "Bedingungen", "nav_contact": "Kontakt",
        "lang_label": "Sprache", "section_get": "App holen", "section_shots": "In der App",
        "section_who": "Wer das veröffentlicht", "status_checking": "Store-Einträge werden geprüft…",
        "status_listed": "Gelistet", "status_coming": "Demnächst",
        "status_not_listed": "Noch nicht gelistet", "status_version": "Version {version}",
        "status_error": "Prüfung gerade nicht möglich",
        "shot_start": "Starten Sie einen Umzug mit alter und neuer Adresse.",
        "shot_setup": "Postfächer einrichten und gespeicherte Anmeldungen übernehmen.",
        "shot_run": "E-Mail-Änderungsseiten in einem geführten Lauf durcharbeiten.",
        "shot_people": "Entwürfe, um andere über die neue Adresse zu informieren.",
        "badge_appstore": "Im App Store laden", "badge_mac": "Im Mac App Store laden",
        "badge_microsoft": "Von Microsoft holen", "badge_play": "Jetzt bei Google Play",
        "fact_trading": "Handelsname", "fact_structure": "Struktur",
        "fact_address": "Anschrift", "fact_dpa": "Datenschutz",
        "fact_contact": "Kontakt", "footer_also": "Auch",
        "platforms_note": "Windows, Mac, iPad und Android (nicht iPhone). Die Inventarliste ist kostenlos. Ein bezahlter geführter Lauf deckt eine alte Adresse für neunzig Tage ab. E-Mails und Passwörter bleiben auf Ihrem Gerät.",
        "shot_setup": "Gespeicherte Anmeldungen übernehmen, beide Postfächer verbinden, dann E-Mails einmal lesen.",
        "shot_people": "Entwürfe, um andere über die neue Adresse zu informieren, nachdem Sie jede Nachricht genehmigt haben.",
        "lang_offer": "Diese Seite gibt es auch auf {language}.",
        "lang_switch": "Auf {language} anzeigen", "lang_stay": "Auf dieser Seite bleiben",
    },
    "ja": {
        "nav_privacy": "プライバシー", "nav_terms": "利用規約", "nav_contact": "お問い合わせ",
        "lang_label": "言語", "section_get": "アプリを入手", "section_shots": "アプリの中身",
        "section_who": "公開者", "status_checking": "ストア情報を確認中…",
        "status_listed": "配信中", "status_coming": "近日公開",
        "status_not_listed": "未配信", "status_version": "バージョン {version}",
        "status_error": "いま確認できません",
        "shot_start": "旧アドレスと新アドレスで移行を開始します。",
        "shot_setup": "受信トレイを設定し、保存済みログインを取り込みます。",
        "shot_run": "ガイド付き実行でメール変更の手順を進めます。",
        "shot_people": "新しいアドレスを伝える下書きを作ります。",
        "badge_appstore": "App Store からダウンロード", "badge_mac": "Mac App Store からダウンロード",
        "badge_microsoft": "Microsoft から入手", "badge_play": "Google Play で手に入れよう",
        "fact_trading": "屋号", "fact_structure": "形態",
        "fact_address": "登録住所", "fact_dpa": "データ保護",
        "fact_contact": "連絡先", "footer_also": "関連",
        "platforms_note": "Windows、Mac、iPad、Android（iPhone 非対応）。一覧の確認は無料。有料のガイド付き実行は、1つの古いアドレスを90日間カバーします。メールとパスワードはデバイスに残ります。",
        "shot_setup": "保存済みログインを取り込み、両方の受信トレイを接続し、メールを1回読みます。",
        "shot_people": "各メッセージを承認したあと、新しいアドレスを伝える下書きを作ります。",
        "lang_offer": "このページは{language}でもご覧いただけます。",
        "lang_switch": "{language}で表示", "lang_stay": "このページのまま",
    },
    "zh-hans": {
        "nav_privacy": "隐私", "nav_terms": "条款", "nav_contact": "联系",
        "lang_label": "语言", "section_get": "获取应用", "section_shots": "应用内一览",
        "section_who": "发布者", "status_checking": "正在查询商店上架状态…",
        "status_listed": "已上架", "status_coming": "即将推出",
        "status_not_listed": "尚未上架", "status_version": "版本 {version}",
        "status_error": "暂时无法查询",
        "shot_start": "用旧地址和新地址开始迁移。",
        "shot_setup": "设置收件箱并导入已保存的登录项。",
        "shot_run": "在引导运行中完成更换邮箱的步骤。",
        "shot_people": "起草通知，告知他人新地址。",
        "badge_appstore": "从 App Store 下载", "badge_mac": "从 Mac App Store 下载",
        "badge_microsoft": "从 Microsoft 获取", "badge_play": "Google Play 上获取",
        "fact_trading": "商号", "fact_structure": "结构",
        "fact_address": "注册地址", "fact_dpa": "数据保护",
        "fact_contact": "联系方式", "footer_also": "另见",
        "platforms_note": "Windows、Mac、iPad 和 Android（不支持 iPhone）。查看清单免费。付费的引导运行覆盖一个旧地址九十天。邮件和密码保留在您的设备上。",
        "shot_setup": "导入已保存的登录项，连接两个收件箱，然后阅读一次邮件。",
        "shot_people": "在批准每封邮件后，起草通知告知他人新地址。",
        "lang_offer": "本页也有{language}版本。",
        "lang_switch": "切换到{language}", "lang_stay": "留在本页",
    },
    "zh-hant": {
        "nav_privacy": "隱私權", "nav_terms": "條款", "nav_contact": "聯絡",
        "lang_label": "語言", "section_get": "取得 App", "section_shots": "App 內一覽",
        "section_who": "發行者", "status_checking": "正在查詢商店上架狀態…",
        "status_listed": "已上架", "status_coming": "即將推出",
        "status_not_listed": "尚未上架", "status_version": "版本 {version}",
        "status_error": "暫時無法查詢",
        "shot_start": "用舊地址與新地址開始遷移。",
        "shot_setup": "設定收件匣並匯入已儲存的登入項目。",
        "shot_run": "在引導執行中完成更換電子郵件的步驟。",
        "shot_people": "起草通知，告知他人新地址。",
        "badge_appstore": "從 App Store 下載", "badge_mac": "從 Mac App Store 下載",
        "badge_microsoft": "從 Microsoft 取得", "badge_play": "Google Play 上取得",
        "fact_trading": "商號", "fact_structure": "結構",
        "fact_address": "註冊地址", "fact_dpa": "資料保護",
        "fact_contact": "聯絡方式", "footer_also": "另見",
        "platforms_note": "Windows、Mac、iPad 與 Android（不支援 iPhone）。查看清單免費。付費的引導執行涵蓋一個舊地址九十天。郵件和密碼保留在您的裝置上。",
        "shot_setup": "匯入已儲存的登入項目，連接兩個收件匣，然後閱讀一次郵件。",
        "shot_people": "在批准每封郵件後，起草通知告知他人新地址。",
        "lang_offer": "本頁也有{language}版本。",
        "lang_switch": "切換到{language}", "lang_stay": "留在本頁",
    },
}


def merge_locale(loc: str) -> dict[str, str]:
    out = dict(EN)
    if loc in OVERRIDES:
        out.update(OVERRIDES[loc])
    for k in KEEP_EN:
        out[k] = EN[k]
    return out


def mt_fill(loc: str, mm: str, base: dict[str, str]) -> dict[str, str]:
    """Fill remaining English keys via MyMemory batch."""
    pending_keys = [k for k, v in base.items() if k not in KEEP_EN and v == EN.get(k) and loc != "en-us"]
    if not pending_keys:
        return base
    # Skip MT for locales we already curated fully enough (overrides cover chrome).
    if loc in OVERRIDES and len(pending_keys) < 8:
        return base
    vals = [EN[k] for k in pending_keys]
    try:
        tr = MyMemoryTranslator(source="en-GB", target=mm)
        done = tr.translate_batch(vals)
        time.sleep(0.6)
        if len(done) != len(pending_keys):
            return base
        for k, t in zip(pending_keys, done):
            if t and t.strip():
                base[k] = t.strip()
    except Exception as exc:  # noqa: BLE001
        print(f"  MT skip {loc}: {exc}")
    return base


def main() -> int:
    cache: dict[str, dict[str, str]] = {}
    if OUT.is_file():
        cache = json.loads(OUT.read_text(encoding="utf-8"))

    for loc, meta in META.items():
        print(f"locale {loc}")
        base = merge_locale(loc)
        # Reuse prior MT fills for keys still English in merge
        prev = cache.get(loc) or {}
        for k, v in prev.items():
            if k in base and base[k] == EN.get(k) and v and v != EN.get(k):
                base[k] = v
        if loc != "en-us" and loc not in OVERRIDES:
            base = mt_fill(loc, meta["mm"], base)
        elif loc in OVERRIDES:
            # Fill any leftover English keys once
            leftover = [k for k in EN if k not in KEEP_EN and base.get(k) == EN[k]]
            if leftover:
                base = mt_fill(loc, meta["mm"], base)
        cache[loc] = base
        OUT.write_text(json.dumps(cache, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"wrote {OUT} ({len(cache)} locales)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
