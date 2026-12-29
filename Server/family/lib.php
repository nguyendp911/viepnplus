<?php
// Nhóm gia đình ViePN Plus: phần dùng chung của máy chủ.
// Máy chủ chỉ giữ dữ liệu đã mã hóa trên điện thoại. Không có khóa giải mã nào ở đây.
declare(strict_types=1);
ini_set('display_errors', '0');
error_reporting(E_ALL);

const VP_VERSION = 1;
const VP_PART = 524288;          // cỡ tối đa của một mảnh ảnh hoặc giọng nói
const VP_ROW = 400000;           // cỡ tối đa của một mục
const VP_MEMBERS = 60;
const VP_ROWS = 20000;

class VpError extends Exception {
    public $kind;
    public $more;
    function __construct(string $kind, string $text = '', array $more = []) {
        parent::__construct($text);
        $this->kind = $kind;
        $this->more = $more;
    }
}

function vp_config(): ?array {
    $file = __DIR__ . '/config.php';
    if (!is_file($file)) return null;
    $c = include $file;
    return is_array($c) ? $c : null;
}

/** Đã có cấu hình thì trang cài đặt không còn việc gì: tự xóa, kể cả khi vừa giải nén bản mới đè lên. */
function vp_tidy(): bool {
    foreach (['cai-dat.php', 'qrcode.js'] as $f) if (is_file(__DIR__ . '/' . $f)) @unlink(__DIR__ . '/' . $f);
    clearstatcache();
    return !is_file(__DIR__ . '/cai-dat.php');
}

function vp_open(array $c): PDO {
    $db = new PDO($c['dsn'], $c['user'] ?? null, $c['pass'] ?? null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
        PDO::ATTR_STRINGIFY_FETCHES => false,
    ]);
    if ($db->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql') $db->exec('SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED');
    return $db;
}

/** Mọi bảng đều bắt đầu bằng viepn_, không đụng tới bảng khác trong cùng cơ sở dữ liệu. */
function vp_tables(PDO $db): void {
    $end = ' ENGINE=InnoDB DEFAULT CHARSET=ascii COLLATE=ascii_bin';
    foreach ([
        'CREATE TABLE IF NOT EXISTS viepn_groups (id CHAR(32) NOT NULL PRIMARY KEY, seq BIGINT NOT NULL, bytes BIGINT NOT NULL, made BIGINT NOT NULL)',
        'CREATE TABLE IF NOT EXISTS viepn_members (id CHAR(32) NOT NULL PRIMARY KEY, grp CHAR(32) NOT NULL, token CHAR(64) NOT NULL, boss SMALLINT NOT NULL, made BIGINT NOT NULL, seen BIGINT NOT NULL, KEY viepn_m (grp))',
        'CREATE TABLE IF NOT EXISTS viepn_invites (code CHAR(64) NOT NULL PRIMARY KEY, grp CHAR(32) NOT NULL, until BIGINT NOT NULL, uses INT NOT NULL, KEY viepn_i (grp))',
        'CREATE TABLE IF NOT EXISTS viepn_rows (grp CHAR(32) NOT NULL, item CHAR(64) NOT NULL, seq BIGINT NOT NULL, author CHAR(32) NOT NULL, gone SMALLINT NOT NULL, size INT NOT NULL, body MEDIUMBLOB NOT NULL, PRIMARY KEY (grp, item), KEY viepn_r (grp, seq))',
        'CREATE TABLE IF NOT EXISTS viepn_parts (grp CHAR(32) NOT NULL, blb CHAR(64) NOT NULL, n INT NOT NULL, total INT NOT NULL, size INT NOT NULL, made BIGINT NOT NULL, PRIMARY KEY (grp, blb, n))',
        'CREATE TABLE IF NOT EXISTS viepn_refs (grp CHAR(32) NOT NULL, item CHAR(64) NOT NULL, blb CHAR(64) NOT NULL, PRIMARY KEY (grp, item, blb), KEY viepn_b (grp, blb))',
    ] as $sql) $db->exec($sql . $end);
}

function vp_id(): string { return bin2hex(random_bytes(16)); }

function vp_ask(PDO $db, string $sql, array $args = []): PDOStatement {
    $s = $db->prepare($sql);
    foreach (array_values($args) as $i => $a) $s->bindValue($i + 1, $a, is_int($a) ? PDO::PARAM_INT : PDO::PARAM_STR);
    $s->execute();
    return $s;
}

function vp_page(string $title, string $body): void {
    header('Content-Type: text/html; charset=utf-8');
    header('Cache-Control: no-store');
    header('Referrer-Policy: no-referrer');
    header('X-Frame-Options: DENY');
    header('X-Robots-Tag: noindex');
    echo '<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>' . htmlspecialchars($title) . '</title><style>
:root{color-scheme:light dark;--nen:#f6f0e2;--the:#fffdf7;--chu:#1d2b28;--nhat:#5c6a66;--rung:#0f3d38;--son:#b3261b}
@media(prefers-color-scheme:dark){:root{--nen:#0e1614;--the:#182421;--chu:#eef0ea;--nhat:#a3b0ab;--rung:#1d6158;--son:#e0604f}}
*{box-sizing:border-box}body{margin:0;background:var(--nen);color:var(--chu);font:17px/1.55 -apple-system,system-ui,"Segoe UI",sans-serif}
main{max-width:560px;margin:0 auto;padding:32px 20px 60px}h1{font:600 30px/1.2 ui-serif,Georgia,serif;margin:0 0 10px}
p{margin:0 0 14px}.nhat{color:var(--nhat);font-size:15px}.the{background:var(--the);border-radius:20px;padding:20px;margin:18px 0}
label{display:block;font-weight:600;margin:14px 0 5px;font-size:15px}input{width:100%;font:inherit;padding:12px 14px;border-radius:12px;border:1px solid #8886;background:transparent;color:inherit}
.nut{display:block;width:100%;margin-top:18px;border:0;border-radius:16px;background:var(--rung);color:#fff;font:inherit;font-weight:600;line-height:1.2;padding:16px;text-align:center;text-decoration:none;cursor:pointer}
.loi{border-left:4px solid var(--son);padding:4px 0 4px 14px;margin:14px 0}code{word-break:break-all;font-size:14px}ol{padding-left:22px}li{margin-bottom:8px}
[hidden]{display:none!important}
</style><main>' . $body . '</main></html>';
}
