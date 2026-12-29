<?php
declare(strict_types=1);
require __DIR__ . '/lib.php';

function vp_say(array $data): void {
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    header('X-Content-Type-Options: nosniff');
    // Luôn trả mã 200, vì nhiều hosting thay trang lỗi 4xx bằng trang riêng của họ.
    echo json_encode($data, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
}
function vp_hex(string $name, int $n): string {
    $v = $_GET[$name] ?? '';
    if (!is_string($v) || !preg_match('/^[0-9a-f]{' . $n . '}$/D', $v)) throw new VpError('bad', $name);
    return $v;
}
function vp_int(string $name): int {
    $v = $_GET[$name] ?? '';
    if (!is_string($v) || !preg_match('/^[0-9]{1,15}$/D', $v)) throw new VpError('bad', $name);
    return (int)$v;
}
function vp_body(int $limit): string {
    if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') throw new VpError('bad', 'method');
    $d = file_get_contents('php://input', false, null, 0, $limit + 1);
    if ($d === false || strlen($d) > $limit) throw new VpError('big');
    return $d;
}
function vp_json(int $limit): array {
    $d = json_decode(vp_body($limit), true, 8);
    if (!is_array($d)) throw new VpError('bad', 'json');
    return $d;
}
function vp_owner(array $c): void {
    $code = $_SERVER['HTTP_X_VIEPN_OWNER'] ?? '';
    if (!hash_equals(hash('sha256', $c['owner']), hash('sha256', $code))) { usleep(300000); throw new VpError('owner'); }
}
function vp_folder(array $c, string $group): string { return __DIR__ . '/kho/' . $c['store'] . '/' . $group; }
function vp_file(array $c, string $group, string $blob, int $n): string { return vp_folder($c, $group) . '/' . substr($blob, 0, 2) . '/' . $blob . '.' . $n; }
function vp_work(PDO $db, callable $do) {
    for ($try = 0; ; $try++) {
        $db->beginTransaction();
        try { $r = $do(); $db->commit(); return $r; }
        catch (Throwable $e) {
            if ($db->inTransaction()) $db->rollBack();
            // Hai máy ghi cùng lúc: thử lại.
            if ($e instanceof PDOException && in_array($e->errorInfo[1] ?? 0, [1205, 1213], true) && $try < 4) { usleep(40000 * ($try + 1)); continue; }
            throw $e;
        }
    }
}
/** Khóa dòng của nhóm, nên mọi thay đổi trong nhóm được xếp thành một hàng. */
function vp_lock(PDO $db, string $g): array {
    $r = vp_ask($db, 'SELECT seq, bytes FROM viepn_groups WHERE id=? FOR UPDATE', [$g])->fetch();
    if (!$r) throw new VpError('removed');
    return $r;
}
function vp_join(PDO $db, string $g, int $boss): array {
    $token = bin2hex(random_bytes(32)); $id = vp_id(); $now = time();
    vp_ask($db, 'INSERT INTO viepn_members (id,grp,token,boss,made,seen) VALUES (?,?,?,?,?,?)', [$id, $g, hash('sha256', $token), $boss, $now, $now]);
    return ['ok' => true, 'group' => $g, 'member' => $id, 'token' => $token, 'boss' => $boss === 1];
}
/** Bỏ các tệp không còn mục nào dùng. Trả về danh sách tệp để xóa sau khi ghi xong. */
function vp_sweep(PDO $db, array $c, string $g, array $blobs): array {
    $files = [];
    foreach (array_unique($blobs) as $b) {
        if (vp_ask($db, 'SELECT 1 FROM viepn_refs WHERE grp=? AND blb=? LIMIT 1', [$g, $b])->fetch()) continue;
        $size = 0;
        foreach (vp_ask($db, 'SELECT n,size FROM viepn_parts WHERE grp=? AND blb=?', [$g, $b])->fetchAll() as $p) { $files[] = vp_file($c, $g, $b, (int)$p['n']); $size += (int)$p['size']; }
        vp_ask($db, 'DELETE FROM viepn_parts WHERE grp=? AND blb=?', [$g, $b]);
        vp_ask($db, 'UPDATE viepn_groups SET bytes=bytes-? WHERE id=?', [$size, $g]);
    }
    return $files;
}
function vp_whole(PDO $db, string $g, string $b): bool {
    $r = vp_ask($db, 'SELECT COUNT(*) AS n, MAX(total) AS t FROM viepn_parts WHERE grp=? AND blb=?', [$g, $b])->fetch();
    return (int)$r['n'] > 0 && (int)$r['n'] === (int)$r['t'];
}

function vp_answer(array $c): ?array {
    $a = $_GET['a'];
    if ($a === 'hello') return ['ok' => true, 'viepn' => VP_VERSION, 'part' => VP_PART];
    $db = vp_open($c);
    $now = time();
    if ($a === 'create') {
        vp_body(100);
        // Nhóm đầu tiên được tạo ngay trong ứng dụng. Từ đó về sau phải có mã chủ, mã này máy của chủ nhóm tự giữ.
        $mark = __DIR__ . '/kho/' . $c['store'] . '/da-tao';
        $first = @fopen($mark, 'x');
        if (!$first) {
            if (!is_file($mark)) throw new VpError('disk');
            vp_owner($c);
        }
        try {
            return vp_work($db, function () use ($db, $now) {
                $g = vp_id();
                vp_ask($db, 'INSERT INTO viepn_groups (id,seq,bytes,made) VALUES (?,0,0,?)', [$g, $now]);
                return vp_join($db, $g, 1);
            }) + ['owner' => $c['owner']];
        } catch (Throwable $e) {
            if ($first) @unlink($mark);
            throw $e;
        }
    }
    if ($a === 'join') {
        $code = vp_json(400)['code'] ?? '';
        if (!is_string($code) || strlen($code) < 32) throw new VpError('invite');
        return vp_work($db, function () use ($db, $code, $now) {
            $i = vp_ask($db, 'SELECT code,grp FROM viepn_invites WHERE code=? AND until>? AND uses>0 FOR UPDATE', [hash('sha256', $code), $now])->fetch();
            if (!$i) throw new VpError('invite');
            vp_lock($db, $i['grp']);
            if ((int)vp_ask($db, 'SELECT COUNT(*) AS n FROM viepn_members WHERE grp=?', [$i['grp']])->fetch()['n'] >= VP_MEMBERS) throw new VpError('full');
            vp_ask($db, 'UPDATE viepn_invites SET uses=uses-1 WHERE code=?', [$i['code']]);
            return vp_join($db, $i['grp'], 0);
        });
    }

    // Từ đây trở đi phải là thành viên.
    $token = $_SERVER['HTTP_X_VIEPN_TOKEN'] ?? '';
    $me = vp_ask($db, 'SELECT id,grp,token,boss,seen FROM viepn_members WHERE id=?', [vp_hex('m', 32)])->fetch();
    if (!$me || !hash_equals($me['token'], hash('sha256', $token))) throw new VpError('removed');
    $g = $me['grp'];
    if ($now - (int)$me['seen'] > 60) vp_ask($db, 'UPDATE viepn_members SET seen=? WHERE id=?', [$now, $me['id']]);

    switch ($a) {
    case 'peek':
        $r = vp_ask($db, 'SELECT COUNT(*) AS n, MAX(seq) AS s FROM viepn_rows WHERE grp=? AND seq>? AND author<>? AND gone=0', [$g, vp_int('since'), $me['id']])->fetch();
        return ['ok' => true, 'n' => (int)$r['n'], 's' => (int)$r['s']];

    case 'pull':
        $since = vp_int('since'); $rows = []; $size = 0; $more = false;
        $top = vp_ask($db, 'SELECT seq,bytes FROM viepn_groups WHERE id=?', [$g])->fetch();
        // Danh sách nhẹ trước, rồi mới đọc nội dung vừa đủ một trang.
        foreach (vp_ask($db, 'SELECT item,seq,size FROM viepn_rows WHERE grp=? AND seq>? AND seq<=? ORDER BY seq LIMIT 501', [$g, $since, (int)$top['seq']])->fetchAll() as $r) {
            if (count($rows) >= 500 || ($rows && $size + (int)$r['size'] > 1500000)) { $more = true; break; }
            $f = vp_ask($db, 'SELECT seq,author,gone,body FROM viepn_rows WHERE grp=? AND item=?', [$g, $r['item']])->fetch();
            $size += (int)$r['size']; $since = (int)$r['seq'];
            // Vừa bị thay bằng bản mới hơn: bản đó sẽ tới ở lượt sau.
            if (!$f || (int)$f['seq'] !== (int)$r['seq']) continue;
            $rows[] = ['i' => $r['item'], 's' => (int)$r['seq'], 'm' => $f['author'], 'g' => (int)$f['gone'] === 1, 'd' => base64_encode($f['body'])];
        }
        $people = [];
        foreach (vp_ask($db, 'SELECT id,boss,made,seen FROM viepn_members WHERE grp=? ORDER BY made,id', [$g])->fetchAll() as $p)
            $people[] = ['id' => $p['id'], 'boss' => (int)$p['boss'] === 1, 'made' => (int)$p['made'], 'seen' => (int)$p['seen']];
        return ['ok' => true, 'seq' => $more ? $since : (int)$top['seq'], 'more' => $more, 'rows' => $rows, 'members' => $people, 'bytes' => (int)$top['bytes'], 'limit' => (int)$c['limit']];

    case 'push':
        $item = vp_hex('i', 64); $base = vp_int('base');
        $in = vp_json(VP_ROW * 2);
        $body = base64_decode((string)($in['d'] ?? ''), true); $blobs = $in['b'] ?? []; $gone = empty($in['g']) ? 0 : 1;
        if ($body === false || strlen($body) < 28 || !is_array($blobs) || count($blobs) > 1600) throw new VpError('bad', 'row');
        if (strlen($body) > VP_ROW) throw new VpError('big');
        foreach ($blobs as $b) if (!is_string($b) || !preg_match('/^[0-9a-f]{64}$/D', $b)) throw new VpError('bad', 'blob');
        $blobs = array_values(array_unique($blobs));
        $files = [];
        $r = vp_work($db, function () use ($db, $c, $g, $me, $item, $base, $body, $blobs, $gone, &$files) {
            $top = vp_lock($db, $g);
            $old = vp_ask($db, 'SELECT seq,author,gone,size,body FROM viepn_rows WHERE grp=? AND item=?', [$g, $item])->fetch();
            if (($old ? (int)$old['seq'] : 0) !== $base)
                return ['ok' => false, 'err' => 'conflict', 'row' => $old ? ['i' => $item, 's' => (int)$old['seq'], 'm' => $old['author'], 'g' => (int)$old['gone'] === 1, 'd' => base64_encode($old['body'])] : null];
            if (!$old && (int)vp_ask($db, 'SELECT COUNT(*) AS n FROM viepn_rows WHERE grp=?', [$g])->fetch()['n'] >= VP_ROWS) throw new VpError('full');
            $grow = strlen($body) - ($old ? (int)$old['size'] : 0);
            if ($grow > 0 && !$gone && (int)$top['bytes'] + $grow > $c['limit']) throw new VpError('space');
            foreach ($blobs as $b) if (!vp_whole($db, $g, $b)) throw new VpError('blob', $b);
            $seq = (int)$top['seq'] + 1;
            vp_ask($db, 'UPDATE viepn_groups SET seq=?, bytes=bytes+? WHERE id=?', [$seq, $grow, $g]);
            $s = $db->prepare($old ? 'UPDATE viepn_rows SET seq=?,author=?,gone=?,size=?,body=? WHERE grp=? AND item=?' : 'INSERT INTO viepn_rows (seq,author,gone,size,body,grp,item) VALUES (?,?,?,?,?,?,?)');
            foreach ([$seq, $me['id'], $gone, strlen($body)] as $k => $v) $s->bindValue($k + 1, $v, is_int($v) ? PDO::PARAM_INT : PDO::PARAM_STR);
            $s->bindValue(5, $body, PDO::PARAM_LOB); $s->bindValue(6, $g); $s->bindValue(7, $item);
            $s->execute();
            $before = array_column(vp_ask($db, 'SELECT blb FROM viepn_refs WHERE grp=? AND item=?', [$g, $item])->fetchAll(), 'blb');
            foreach (array_diff($blobs, $before) as $b) vp_ask($db, 'INSERT INTO viepn_refs (grp,item,blb) VALUES (?,?,?)', [$g, $item, $b]);
            $left = array_diff($before, $blobs);
            foreach ($left as $b) vp_ask($db, 'DELETE FROM viepn_refs WHERE grp=? AND item=? AND blb=?', [$g, $item, $b]);
            // Tệp tải lên dở từ hơn ba ngày trước cũng được dọn.
            if ($seq % 50 === 0) foreach (vp_ask($db, 'SELECT blb FROM viepn_parts p WHERE grp=? AND NOT EXISTS (SELECT 1 FROM viepn_refs r WHERE r.grp=p.grp AND r.blb=p.blb) GROUP BY blb HAVING MAX(made)<? LIMIT 200', [$g, time() - 259200])->fetchAll() as $o) $left[] = $o['blb'];
            $files = vp_sweep($db, $c, $g, $left);
            return ['ok' => true, 's' => $seq];
        });
        foreach ($files as $f) @unlink($f);
        return $r;

    case 'has':
        $list = vp_json(200000)['b'] ?? []; $out = [];
        if (!is_array($list) || count($list) > 1600) throw new VpError('bad', 'blobs');
        foreach ($list as $b) if (is_string($b) && preg_match('/^[0-9a-f]{64}$/D', $b) && vp_whole($db, $g, $b)) $out[] = $b;
        return ['ok' => true, 'b' => $out];

    case 'part':
        $b = vp_hex('b', 64); $n = vp_int('n'); $file = vp_file($c, $g, $b, $n);
        if (($_SERVER['REQUEST_METHOD'] ?? '') === 'GET') {
            if (!vp_ask($db, 'SELECT 1 FROM viepn_parts WHERE grp=? AND blb=? AND n=?', [$g, $b, $n])->fetch() || !is_file($file)) throw new VpError('blob', $b);
            header('Content-Type: application/octet-stream'); header('Cache-Control: no-store'); header('Content-Length: ' . filesize($file));
            readfile($file);
            return null;
        }
        $total = vp_int('of'); $d = vp_body(VP_PART);
        if ($total < 1 || $total > 400 || $n >= $total || strlen($d) < 28) throw new VpError('bad', 'part');
        $dir = dirname($file);
        if (!is_dir($dir) && !@mkdir($dir, 0755, true) && !is_dir($dir)) throw new VpError('disk');
        return vp_work($db, function () use ($db, $c, $g, $b, $n, $total, $d, $file, $now) {
            $top = vp_lock($db, $g);
            if (vp_whole($db, $g, $b)) return ['ok' => true];
            $old = vp_ask($db, 'SELECT size FROM viepn_parts WHERE grp=? AND blb=? AND n=?', [$g, $b, $n])->fetch();
            $grow = strlen($d) - ($old ? (int)$old['size'] : 0);
            if ((int)$top['bytes'] + $grow > $c['limit']) throw new VpError('space');
            $temp = $file . '.' . vp_id();
            if (@file_put_contents($temp, $d) !== strlen($d) || !@rename($temp, $file)) { @unlink($temp); throw new VpError('disk'); }
            vp_ask($db, 'DELETE FROM viepn_parts WHERE grp=? AND blb=? AND (n=? OR total<>?)', [$g, $b, $n, $total]);
            vp_ask($db, 'INSERT INTO viepn_parts (grp,blb,n,total,size,made) VALUES (?,?,?,?,?,?)', [$g, $b, $n, $total, strlen($d), $now]);
            vp_ask($db, 'UPDATE viepn_groups SET bytes=bytes+? WHERE id=?', [$grow, $g]);
            return ['ok' => true];
        });

    case 'invite':
        vp_body(100);
        $code = bin2hex(random_bytes(20)); $until = $now + 3 * 86400;
        vp_ask($db, 'DELETE FROM viepn_invites WHERE until<=?', [$now]);
        vp_ask($db, 'INSERT INTO viepn_invites (code,grp,until,uses) VALUES (?,?,?,30)', [hash('sha256', $code), $g, $until]);
        return ['ok' => true, 'code' => $code, 'until' => $until];
    case 'uninvite':
        vp_body(100);
        vp_ask($db, 'DELETE FROM viepn_invites WHERE grp=?', [$g]);
        return ['ok' => true];
    case 'own':
        vp_body(100); vp_owner($c);
        vp_ask($db, 'UPDATE viepn_members SET boss=1 WHERE id=?', [$me['id']]);
        return ['ok' => true];
    case 'kick':
        vp_body(100);
        if ((int)$me['boss'] !== 1) throw new VpError('boss');
        vp_ask($db, 'DELETE FROM viepn_members WHERE id=? AND grp=?', [vp_hex('who', 32), $g]);
        // Người bị mời ra có thể còn giữ mã mời cũ.
        vp_ask($db, 'DELETE FROM viepn_invites WHERE grp=?', [$g]);
        return ['ok' => true];
    case 'leave':
        vp_body(100);
        return vp_work($db, function () use ($db, $g, $me) {
            vp_lock($db, $g);
            vp_ask($db, 'DELETE FROM viepn_members WHERE id=?', [$me['id']]);
            // Chủ nhóm rời đi thì người vào sớm nhất thay.
            if (!vp_ask($db, 'SELECT 1 FROM viepn_members WHERE grp=? AND boss=1 LIMIT 1', [$g])->fetch()) {
                $next = vp_ask($db, 'SELECT id FROM viepn_members WHERE grp=? ORDER BY made,id LIMIT 1', [$g])->fetch();
                if ($next) vp_ask($db, 'UPDATE viepn_members SET boss=1 WHERE id=?', [$next['id']]);
            }
            return ['ok' => true];
        });
    case 'close':
        vp_body(100);
        if ((int)$me['boss'] !== 1) throw new VpError('boss');
        vp_work($db, function () use ($db, $g) {
            vp_lock($db, $g);
            foreach (['viepn_refs', 'viepn_parts', 'viepn_rows', 'viepn_invites', 'viepn_members'] as $t) vp_ask($db, "DELETE FROM $t WHERE grp=?", [$g]);
            vp_ask($db, 'DELETE FROM viepn_groups WHERE id=?', [$g]);
        });
        $home = vp_folder($c, $g);
        foreach (glob($home . '/*/*') ?: [] as $f) @unlink($f);
        foreach (glob($home . '/*') ?: [] as $f) @rmdir($f);
        @rmdir($home);
        return ['ok' => true];
    }
    throw new VpError('bad', 'action');
}

$config = vp_config();
if ($config) vp_tidy();
if (isset($_GET['a']) && is_string($_GET['a'])) {
    try {
        if (!$config) throw new VpError('setup');
        $r = vp_answer($config);
        if ($r !== null) vp_say($r);
    } catch (VpError $e) {
        vp_say(['ok' => false, 'err' => $e->kind, 'text' => $e->getMessage()] + $e->more);
    } catch (Throwable $e) {
        error_log('ViePN gia dinh: ' . $e->getMessage());
        vp_say(['ok' => false, 'err' => 'server']);
    }
    return;
}
if (!$config) {
    if (is_file(__DIR__ . '/cai-dat.php')) header('Location: cai-dat.php');
    else vp_page('Chưa cài đặt', '<h1>Chưa cài đặt</h1><p>Thiếu tệp cấu hình. Hãy giải nén lại family.zip vào thư mục này rồi mở lại trang.</p>');
    return;
}
// Khóa của nhóm nằm sau dấu # nên trình duyệt không bao giờ gửi nó lên máy chủ.
vp_page('Nhóm gia đình ViePN Plus', '<h1>Nhóm gia đình</h1>
<div id="co" hidden><p>Bạn được mời vào nhóm gia đình trên ViePN Plus. Mở bằng iPhone đã cài ứng dụng.</p>
<a class="nut" id="mo" href="#">Mở trong ViePN Plus</a>
<p class="nhat" style="margin-top:16px">Bấm mà không thấy gì? Nếu đang xem trong Zalo hoặc Messenger, hãy chọn “Mở bằng Safari” rồi bấm lại. Máy chưa có ViePN Plus thì hỏi người gửi cách cài. Ai có liên kết này đều vào được nhóm trong ba ngày, đừng đăng nơi công khai.</p></div>
<div id="khong"><p>Đây là nơi giữ dữ liệu chung của gia đình. Mọi thứ đã được khóa trên điện thoại trước khi gửi lên, trang này không đọc được nội dung.</p>
<p class="nhat">Để vào nhóm, hãy mở liên kết mời hoặc quét mã QR do người nhà gửi.</p></div>
<script>var h=location.hash.slice(1);if(/^[A-Za-z0-9_.-]{40,200}$/.test(h)){document.getElementById("co").hidden=false;document.getElementById("khong").hidden=true;
document.getElementById("mo").href="viepn://nhom/moi?u="+encodeURIComponent(location.origin+location.pathname.replace(/index\.php$/,""))+"#"+h}</script>');
