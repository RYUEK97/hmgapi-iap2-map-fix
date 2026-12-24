import java.io.File;
import java.io.RandomAccessFile;
import java.util.ArrayList;
import java.util.List;

/**
 * 이 차의 Iap2ServerApp.odex를 읽어 카플레이 길안내 스위치(원래 이름 iAP2UsedRouteGuidance)의 지금 이름을 찾는다. 읽기만 한다.
 * 이름으로 짐작하지 않고, 지원 기능을 정하는 함수 안의 두 근거가 같은 필드를 가리킬 때만 답한다:
 *   1) 속성 "persist.sys.iap2.route"의 값을 읽어 넣는 필드
 *   2) 로그 문구 "... iAP2UsedRouteGuidance["가 출력하는 필드
 * 출력: "OK <클래스> <함수> <필드>" 또는 "NO <이유>"
 */
public class RgProbe {
    static final String PKG = "Lcom/tcc/iap2server/";
    byte[] b; int base;
    static final int[] SIZE = new int[256];
    static {
        String t = "00-01:1 02:2 03:3 04:1 05:2 06:3 07:1 08:2 09:3 0a-12:1 13:2 14:3 15-16:2 17:3 18:5 19-1a:2 1b:3 1c:2 1d-1e:1 1f-20:2 21:1 22-23:2"
            + " 24-26:3 27-28:1 29:2 2a-2c:3 2d-3d:2 3e-43:1 44-6d:2 6e-72:3 73:1 74-78:3 79-8f:1 90-af:2 b0-cf:1 d0-e2:2 e3-eb:2 ec:1 ed:2 ee-f0:3 f1:1"
            + " f2-f7:2 f8-fb:3 fc-fe:2 ff:1";
        for (String s : t.split(" ")) {
            String[] p = s.split(":"), r = p[0].split("-");
            for (int i = Integer.parseInt(r[0], 16); i <= Integer.parseInt(r[r.length - 1], 16); i++) SIZE[i] = Integer.parseInt(p[1]);
        }
    }
    static class No extends Exception { No(String s) { super(s); } }

    int u1(int a) { return b[a] & 255; }
    int u2(int a) { return u1(a) | u1(a + 1) << 8; }
    int u4(int a) { return u2(a) | u2(a + 2) << 16; }
    int h(int o) { return base + u4(base + o); }
    int pos;
    int uleb() { int r = 0, s = 0, x; do { x = u1(pos++); r |= (x & 127) << s; s += 7; } while (x > 127); return r; }
    String str(int i) throws Exception {
        pos = base + u4(h(0x3c) + 4 * i); uleb();
        int e = pos; while (b[e] != 0) e++;
        return new String(b, pos, e - pos, "UTF-8");
    }
    String type(int i) throws Exception { return str(u4(h(0x44) + 4 * i)); }

    /** 함수 안의 문자열·정적 int 필드 명령을 순서대로: {"s", 문자열} {"get"|"put", "클래스 이름"} */
    List<String[]> events(int code) throws Exception {
        List<String[]> out = new ArrayList<String[]>();
        int n = u4(code + 12), start = code + 16, i = 0;
        while (i < n) {
            int at = start + i * 2, u = u2(at), op = u & 255;
            if (op == 0 && u != 0) {
                if (u == 0x100) i += 4 + u2(at + 2) * 2;
                else if (u == 0x200) i += 2 + u2(at + 2) * 4;
                else if (u == 0x300) i += 4 + (u2(at + 2) * u4(at + 4) + 1) / 2;
                else i++;
                continue;
            }
            if (op == 0x1a) out.add(new String[] { "s", str(u2(at + 2)) });
            else if (op == 0x1b) out.add(new String[] { "s", str(u4(at + 2)) });
            else if (op == 0x60 || op == 0x67) {
                int f = h(0x54) + 8 * u2(at + 2);
                out.add(new String[] { op == 0x60 ? "get" : "put", type(u2(f)) + " " + type(u2(f + 2)) + " " + str(u4(f + 4)) });
            }
            i += SIZE[op];
        }
        return out;
    }
    static boolean has(List<String[]> ev, String s) { for (String[] e : ev) if (e[0].equals("s") && e[1].equals(s)) return true; return false; }
    /** 문구 뒤, 다음 문구 전의 첫 get/put이 가리키는 필드. 문구가 두 번 나오면 답하지 않는다 */
    static String after(List<String[]> ev, String text, boolean ends, String kind) throws No {
        String hit = null; int n = 0;
        for (int i = 0; i < ev.size(); i++) {
            String[] e = ev.get(i);
            if (!e[0].equals("s") || !(ends ? e[1].endsWith(text) : e[1].equals(text))) continue;
            n++;
            for (int k = i + 1; k < ev.size() && !ev.get(k)[0].equals("s"); k++) if (ev.get(k)[0].equals(kind)) { hit = ev.get(k)[1]; break; }
        }
        if (n != 1 || hit == null) throw new No("evidence " + text + " x" + n);
        return hit;
    }

    String run(File f) throws Exception {
        RandomAccessFile r = new RandomAccessFile(f, "r");
        try {
            if (r.length() > 16 << 20) throw new No("file too big");
            b = new byte[(int) r.length()]; r.readFully(b);
        } finally { r.close(); }
        base = b[0] == 'd' && b[1] == 'e' && b[2] == 'y' ? u4(8) : 0;
        if (b[base] != 'd' || b[base + 1] != 'e' || b[base + 2] != 'x') throw new No("not a dex");
        String found = null;
        for (int c = 0; c < u4(base + 0x60); c++) {
            int d = h(0x64) + 32 * c, data = u4(d + 24);
            String cls = type(u4(d));
            if (!cls.startsWith(PKG) || data == 0) continue;
            pos = base + data;
            int sf = uleb(), nf = uleb(), dm = uleb(), vm = uleb();
            List<Integer> statics = new ArrayList<Integer>(), ms = new ArrayList<Integer>();
            for (int i = 0, x = 0; i < sf + nf; i++) { if (i == sf) x = 0; x += uleb(); uleb(); if (i < sf) statics.add(x); }
            for (int i = 0, x = 0; i < dm + vm; i++) { if (i == dm) x = 0; x += uleb(); int fl = uleb(), co = uleb(); if (co != 0 && (fl & 8) == 0) { ms.add(x); ms.add(co); } }
            for (int i = 0; i < ms.size(); i += 2) {
                List<String[]> ev = events(base + ms.get(i + 1));
                if (!has(ev, "persist.sys.iap2.eaprotocol") || !has(ev, "persist.sys.iap2.vehicleinfo")) continue;
                int m = h(0x5c) + 8 * ms.get(i), p = h(0x4c) + 12 * u2(m + 2);
                if (!type(u4(p + 4)).equals("V") || u4(p + 8) != 0) throw new No("unexpected method shape");
                if (found != null) throw new No("two methods fit");
                String a = after(ev, "persist.sys.iap2.route", false, "put"), g = after(ev, "iAP2UsedRouteGuidance[", true, "get");
                if (!a.equals(g)) throw new No("evidence differs: " + a + " / " + g);
                String name = null;
                for (int x : statics) { int q = h(0x54) + 8 * x; if ((type(u2(q)) + " " + type(u2(q + 2)) + " " + str(u4(q + 4))).equals(a)) name = str(u4(q + 4)); }
                if (name == null || !a.startsWith(cls + " I ")) throw new No("field isn't the class's own static int");
                String mn = str(u4(m + 4));
                if (!name.matches("\\w+") || !mn.matches("\\w+")) throw new No("name");
                found = cls.substring(1, cls.length() - 1).replace('/', '.') + " " + mn + " " + name;
            }
        }
        if (found == null) throw new No("no method fits");
        return "OK " + found;
    }
    public static void main(String[] a) {
        String o;
        try { o = new RgProbe().run(new File(a[0])); }
        catch (No e) { o = "NO " + e.getMessage(); }
        catch (Throwable e) { o = "NO " + e; }
        System.out.println(o);
    }
}
