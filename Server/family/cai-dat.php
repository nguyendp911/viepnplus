<?php
declare(strict_types=1);
require __DIR__ . '/lib.php';

$e = function ($s) { return htmlspecialchars((string)$s, ENT_QUOTES); };
if (is_file(__DIR__ . '/config.php')) {
    vp_page('Đã cài đặt', '<h1>Đã cài đặt xong</h1><p>Máy chủ của gia đình đang chạy. Trang này không hiện lại mã chủ nhóm.</p><p class="nhat">Cần xem lại mã chủ: mở tệp <code>config.php</code> trong Quản lý tệp của hosting, dòng <code>owner</code>.</p>');
    return;
}
$missing = [];
if (PHP_VERSION_ID < 70200) $missing[] = 'PHP từ 7.2 trở lên (đang là ' . PHP_VERSION . ')';
if (!extension_loaded('pdo_mysql')) $missing[] = 'phần mở rộng pdo_mysql của PHP';
if (!is_writable(__DIR__)) $missing[] = 'quyền ghi vào thư mục này (đặt quyền 755)';
if (!is_writable(__DIR__ . '/kho')) $missing[] = 'quyền ghi vào thư mục kho (đặt quyền 755)';
$https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https' || ($_SERVER['SERVER_PORT'] ?? '') === '443';
$local = in_array($_SERVER['REMOTE_ADDR'] ?? '', ['127.0.0.1', '::1'], true);
$error = '';
$v = ['host' => 'localhost', 'name' => '', 'user' => ''];
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'POST' && !$missing) {
    foreach ($v as $k => $_) $v[$k] = trim(is_string($_POST[$k] ?? null) ? $_POST[$k] : '');
    $pass = is_string($_POST['pass'] ?? null) ? $_POST['pass'] : '';
    try {
        if (!preg_match('/^[A-Za-z0-9.\-]+(:[0-9]+)?$/D', $v['host']) || !preg_match('/^[^;=\s]+$/D', $v['name'])) throw new VpError('bad', 'Địa chỉ máy chủ hoặc tên cơ sở dữ liệu không đúng.');
        [$host, $port] = array_pad(explode(':', $v['host']), 2, '3306');
        $c = ['dsn' => "mysql:host=$host;port=$port;dbname={$v['name']};charset=utf8mb4", 'user' => $v['user'], 'pass' => $pass,
              'owner' => bin2hex(random_bytes(16)), 'store' => bin2hex(random_bytes(12)), 'limit' => 2 * 1024 * 1024 * 1024];
        vp_tables(vp_open($c));
        $store = __DIR__ . '/kho/' . $c['store'];
        if (!mkdir($store, 0755)) throw new VpError('disk', 'Không tạo được thư mục chứa ảnh trong kho.');
        file_put_contents($store . '/index.html', '');
        $text = "<?php\n// Cấu hình Nhóm gia đình. Đừng gửi tệp này cho ai.\n// owner: mã chủ nhóm. limit: dung lượng tối đa của một nhóm, tính bằng byte.\nreturn " . var_export($c, true) . ";\n";
        $f = @fopen(__DIR__ . '/config.php', 'x');
        if (!$f || fwrite($f, $text) !== strlen($text)) throw new VpError('disk', 'Không ghi được config.php. Hãy kiểm tra quyền của thư mục.');
        fclose($f);
        @chmod(__DIR__ . '/config.php', 0600);
        if (function_exists('opcache_invalidate')) @opcache_invalidate(__DIR__ . '/config.php', true);
        $qr = 'viepn://nhom/chu#' . $c['owner'];
        vp_page('Cài đặt xong', '<h1>Cài đặt xong</h1><p>Còn một bước: tạo nhóm trên iPhone của bạn.</p>
<div class="the"><p><b>Đang xem trên iPhone?</b> Bấm nút này.</p><a class="nut" id="mo" href="#">Tạo nhóm trong ViePN Plus</a></div>
<div class="the"><p><b>Đang xem trên máy tính?</b> Mở Camera trên iPhone rồi quét mã này.</p><div id="qr"></div>
<p class="nhat">Hoặc trong ViePN Plus, vào Nhóm gia đình, chọn Tạo nhóm rồi dán mã chủ:</p><p><code>' . $e($c['owner']) . '</code></p></div>
<p class="nhat">Mã này chỉ dành cho bạn, đừng gửi cho người nhà. Để mời người nhà, hãy dùng nút Mời trong ứng dụng.</p>
<script src="qrcode.js"></script><script>var u=location.origin+location.pathname.replace(/cai-dat\.php$/,""),l="viepn://nhom/chu?u="+encodeURIComponent(u)+"#' . $e($c['owner']) . '";
document.getElementById("mo").href=l;var q=qrcode(0,"M");q.addData(l);q.make();document.getElementById("qr").innerHTML=q.createSvgTag({scalable:true,margin:0})</script>');
        return;
    } catch (PDOException $x) {
        $n = (int)($x->errorInfo[1] ?? $x->getCode());
        $error = $n === 1045 ? 'Tên đăng nhập hoặc mật khẩu MySQL không đúng.' : ($n === 1049 || $n === 1044 ? 'Không mở được cơ sở dữ liệu này. Kiểm tra tên, và nhớ thêm người dùng vào cơ sở dữ liệu với đủ quyền.' : 'Không kết nối được MySQL: ' . $x->getMessage());
    } catch (Throwable $x) { $error = $x->getMessage(); }
}
$body = '<h1>Cài đặt Nhóm gia đình</h1><p>Điền thông tin MySQL bạn vừa tạo trên hosting. Chỉ làm một lần.</p>';
if (!$https && !$local) $body .= '<p class="loi">Trang này đang mở bằng http. Ứng dụng chỉ kết nối qua https, hãy mở lại bằng địa chỉ https:// trước khi điền.</p>';
if ($missing) $body .= '<div class="loi"><p><b>Hosting còn thiếu:</b></p><ol><li>' . implode('</li><li>', array_map($e, $missing)) . '</li></ol><p>Sửa xong thì tải lại trang.</p></div>';
if ($error) $body .= '<p class="loi">' . $e($error) . '</p>';
$body .= '<form method="post" class="the" autocomplete="off"><label for="n">Tên cơ sở dữ liệu</label><input id="n" name="name" required value="' . $e($v['name']) . '">
<label for="u">Tên người dùng</label><input id="u" name="user" required value="' . $e($v['user']) . '"><label for="p">Mật khẩu</label><input id="p" name="pass" type="password">
<label for="h">Máy chủ MySQL</label><input id="h" name="host" required value="' . $e($v['host']) . '"><button class="nut"' . ($missing ? ' disabled' : '') . '>Cài đặt</button></form>
<p class="nhat">Các bảng mới đều có tên bắt đầu bằng viepn_, dữ liệu sẵn có không bị đụng tới.</p>';
vp_page('Cài đặt Nhóm gia đình', $body);
