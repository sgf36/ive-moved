<?php
/**
 * Same-origin store catalogue status for I've Moved.
 *
 * Public catalogues only — no ASC JWT, Partner Center, or Play service account.
 * Returns published version / listed-or-not. Does NOT show In review / In certification.
 *
 * Cache: ~12 minutes on disk under the system temp directory.
 */
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: public, max-age=300');
header('Access-Control-Allow-Origin: https://ivemoved.spencerfields.com');
header('Access-Control-Allow-Methods: GET');
header('Vary: Origin');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

$CACHE_TTL = 720; // seconds
$cacheFile = sys_get_temp_dir() . '/ivemoved-store-status.json';

if (is_file($cacheFile) && (time() - filemtime($cacheFile)) < $CACHE_TTL) {
    readfile($cacheFile);
    exit;
}

$APPLE_ID = '6848817079';
$MS_ID = '9MW1D42X75SR';
$PLAY_ID = 'com.ivemoved.app';

$now = gmdate('c');
$stores = [];

function http_get($url, $timeout = 12) {
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_FOLLOWLOCATION => true,
        CURLOPT_TIMEOUT => $timeout,
        CURLOPT_USERAGENT => 'IveMovedSiteStatus/1.0 (+https://ivemoved.spencerfields.com/)',
        CURLOPT_HTTPHEADER => ['Accept: application/json, text/html;q=0.9,*/*;q=0.8'],
    ]);
    $body = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
    $err = curl_error($ch);
    curl_close($ch);
    return [$code, $body, $err];
}

function apple_lookup($entity = null) {
    global $APPLE_ID, $now;
    $url = 'https://itunes.apple.com/lookup?id=' . rawurlencode($APPLE_ID);
    if ($entity) {
        $url .= '&entity=' . rawurlencode($entity);
    }
    [$code, $body, $err] = http_get($url);
    if ($code !== 200 || !$body) {
        return [false, null, $err ?: ('HTTP ' . $code)];
    }
    $json = json_decode($body, true);
    if (!is_array($json)) {
        return [false, null, 'bad json'];
    }
    $wantKind = ($entity === 'macSoftware') ? 'mac-software' : 'software';
    foreach (($json['results'] ?? []) as $row) {
        if (($row['kind'] ?? '') === $wantKind && !empty($row['version'])) {
            return [true, (string) $row['version'], null];
        }
    }
    // Fail closed: empty / wrong kind => not listed.
    return [false, null, null];
}

function microsoft_lookup() {
    global $MS_ID;
    $url = 'https://displaycatalog.mp.microsoft.com/v7.0/products/'
        . rawurlencode($MS_ID)
        . '?market=GB&languages=en-GB&ms-cv=0';
    [$code, $body, $err] = http_get($url);
    if ($code === 404) {
        return [false, null, null];
    }
    if ($code !== 200 || !$body) {
        return [false, null, $err ?: ('HTTP ' . $code)];
    }
    $json = json_decode($body, true);
    $product = $json['Product'] ?? (($json['Products'][0] ?? null));
    if (!$product) {
        return [false, null, null];
    }
    $lang = strtolower((string) (($product['LocalizedProperties'][0]['Language'] ?? '')));
    // Neutral language means no localised listing copy is live.
    if ($lang === '' || $lang === 'neutral') {
        return [false, null, null];
    }
    $version = null;
    foreach (($product['DisplaySkuAvailabilities'] ?? []) as $avail) {
        $pkgs = $avail['Sku']['Properties']['Packages'] ?? [];
        foreach ($pkgs as $pkg) {
            $raw = $pkg['Version'] ?? $pkg['PackageVersion'] ?? null;
            if ($raw === null || $raw === '') {
                continue;
            }
            $v = (int) $raw;
            $major = $v >> 48;
            $minor = ($v >> 32) & 0xFFFF;
            $build = ($v >> 16) & 0xFFFF;
            $rev = $v & 0xFFFF;
            $version = $major . '.' . $minor . '.' . $build;
            if ($rev !== 0) {
                $version .= '.' . $rev;
            }
            break 2;
        }
    }
    if ($version === null) {
        // Listed but version unreadable — still mark listed without inventing a version.
        return [true, null, null];
    }
    return [true, $version, null];
}

function play_lookup() {
    global $PLAY_ID;
    $url = 'https://play.google.com/store/apps/details?id=' . rawurlencode($PLAY_ID) . '&hl=en_GB';
    [$code, $body, $err] = http_get($url, 18);
    if ($code === 404) {
        return [false, null, null];
    }
    if ($code !== 200 || !$body) {
        return [false, null, $err ?: ('HTTP ' . $code)];
    }
    $version = null;
    if (preg_match('/\\[\\[\\["(\\d+\\.\\d+(?:\\.\\d+)?)"\\]\\]/', $body, $m)) {
        $version = $m[1];
    } elseif (preg_match('/\\[\\["(\\d+\\.\\d+\\.\\d+)"\\]/', $body, $m)) {
        $version = $m[1];
    }
    return [true, $version, null];
}

// Apple iPad / iOS (shared Apple ID with Mac).
[$listed, $ver, $err] = apple_lookup(null);
$stores[] = [
    'id' => 'apple',
    'name' => 'App Store (iPad)',
    'listed' => (bool) $listed,
    'version' => $ver,
    'url' => 'https://apps.apple.com/app/id' . $APPLE_ID,
    'checkedAt' => $now,
    'error' => $err,
];

// Mac App Store — require kind mac-software (iOS results must not count).
[$listed, $ver, $err] = apple_lookup('macSoftware');
$stores[] = [
    'id' => 'mac',
    'name' => 'Mac App Store',
    'listed' => (bool) $listed,
    'version' => $ver,
    'url' => 'https://apps.apple.com/app/id' . $APPLE_ID,
    'checkedAt' => $now,
    'error' => $err,
];

[$listed, $ver, $err] = microsoft_lookup();
$stores[] = [
    'id' => 'microsoft',
    'name' => 'Microsoft Store',
    'listed' => (bool) $listed,
    'version' => $ver,
    'url' => 'https://apps.microsoft.com/detail/' . $MS_ID,
    'checkedAt' => $now,
    'error' => $err,
];

[$listed, $ver, $err] = play_lookup();
$stores[] = [
    'id' => 'play',
    'name' => 'Google Play',
    'listed' => (bool) $listed,
    'version' => $ver,
    'url' => 'https://play.google.com/store/apps/details?id=' . $PLAY_ID,
    'checkedAt' => $now,
    'error' => $err,
];

$payload = json_encode(
    ['stores' => $stores, 'generatedAt' => $now],
    JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE
);

@file_put_contents($cacheFile, $payload);
echo $payload;
