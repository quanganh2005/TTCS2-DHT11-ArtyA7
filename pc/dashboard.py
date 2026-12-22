import argparse
import csv
import math
import random
import time
from collections import deque

import matplotlib
matplotlib.rcParams["font.family"] = "sans-serif"
matplotlib.rcParams["font.sans-serif"] = ["Segoe UI", "Arial", "DejaVu Sans"]
matplotlib.rcParams["font.monospace"] = ["Consolas", "DejaVu Sans Mono"]
from matplotlib.figure import Figure
from matplotlib.patches import FancyBboxPatch, Rectangle

try:
    import serial
except ImportError:
    serial = None

PORT = "COM7"
BAUD = 115200
NPTS = 120

THEMES = {
    "dark": dict(bg="#0b1220", card="#151f33", border="#26334f", text="#e8eefc",
                 sub="#8fa3c7", grid="#25324d", t="#ff6b6b", h="#4dabf7",
                 ok="#51cf66", warn="#ffa94d", bad="#ff6b6b", hi="#b197fc",
                 thr="#ffd43b", btn="#1f2d4a", hover="#2d4272"),
    "light": dict(bg="#f4f7fc", card="#ffffff", border="#d5deee", text="#13203a",
                  sub="#5a6b8c", grid="#dde4f0", t="#d6336c", h="#1971c2",
                  ok="#2f9e44", warn="#e8590c", bad="#e03131", hi="#7048e8",
                  thr="#e67700", btn="#e3eaf7", hover="#cfdaf1"),
}

STATUS = {0: ("OK", "ok"), 1: ("TIMEOUT", "bad"), 2: ("CHECKSUM", "warn")}


class State:
    def __init__(self):
        self.t0 = time.time()
        self.pts = deque(maxlen=NPTS)
        self.log = deque(maxlen=9)
        self.n_ok = 0
        self.n_err = 0
        self.tmin = self.tmax = self.hmin = self.hmax = None
        self.tsum = 0
        self.hsum = 0
        self.last = None
        self.last_clock = "--:--:--"
        self.running = True
        self.period = 2
        self.thr = 30
        self.port = PORT
        self.connected = False
        self.demo = False
        self.msg = ""
        self.msg_until = 0

    def add(self, seq, t, h, s, now=None):
        now = time.time() if now is None else now
        self.last = (seq, t, h, s)
        self.last_clock = time.strftime("%H:%M:%S", time.localtime(now))
        self.log.appendleft((seq, self.last_clock, t, h, s))
        if s == 0:
            self.n_ok += 1
            self.pts.append((now - self.t0, t, h))
            self.tsum += t
            self.hsum += h
            self.tmin = t if self.tmin is None else min(self.tmin, t)
            self.tmax = t if self.tmax is None else max(self.tmax, t)
            self.hmin = h if self.hmin is None else min(self.hmin, h)
            self.hmax = h if self.hmax is None else max(self.hmax, h)
        else:
            self.n_err += 1


def temp_color(t, thr, c):
    if t >= thr:
        return c["bad"]
    if t < 20:
        return c["h"]
    return c["ok"]


def hum_info(h, c):
    if h < 30:
        return c["warn"], "khô"
    if h > 70:
        return c["hi"], "ẩm cao"
    return c["h"], "dễ chịu"


def style_axis(ax, c):
    ax.set_facecolor(c["card"])
    ax.tick_params(colors=c["sub"], labelsize=9)
    ax.grid(True, color=c["grid"], lw=0.8)
    for s in ax.spines.values():
        s.set_color(c["border"])


def style_axis(ax, c, k=1.0):
    ax.set_facecolor(c["card"])
    ax.tick_params(colors=c["sub"], labelsize=9 * k)
    ax.grid(True, color=c["grid"], lw=0.8)
    for s in ax.spines.values():
        s.set_color(c["border"])


def draw_charts(ax_t, ax_h, st, c, k=1.0):
    for ax in (ax_t, ax_h):
        ax.clear()
        style_axis(ax, c, k)
    ax_t.tick_params(labelbottom=False)
    ax_t.set_ylabel("Nhiệt độ (°C)", color=c["text"], fontsize=10 * k)
    ax_h.set_ylabel("Độ ẩm (%)", color=c["text"], fontsize=10 * k)
    ax_h.set_xlabel("Thời gian (s)", color=c["sub"], fontsize=9 * k)
    pts = list(st.pts)
    if not pts:
        for ax in (ax_t, ax_h):
            ax.text(0.5, 0.5, "Đang chờ dữ liệu từ board...", transform=ax.transAxes,
                    ha="center", va="center", color=c["sub"], fontsize=12 * k)
        return
    xs = [p[0] for p in pts]
    ts = [p[1] for p in pts]
    hs = [p[2] for p in pts]
    x0 = xs[0]
    x1 = max(xs[-1], x0 + 10)
    x1 = x1 + (x1 - x0) * 0.06

    lo = min(min(ts), st.thr) - 1.5
    top = max(max(ts), st.thr)
    hi = top + max(2.0, 0.3 * (top - lo))
    ax_t.axhline(st.thr, color=c["thr"], ls="--", lw=1.2, label=f"Ngưỡng {st.thr} °C")
    ax_t.fill_between(xs, ts, lo, color=c["t"], alpha=0.15)
    ax_t.plot(xs, ts, color=c["t"], lw=2.2, marker="o", ms=3.5)
    ax_t.set_ylim(lo, hi)
    ax_t.set_xlim(x0, x1)
    ax_t.annotate(f"{ts[-1]} °C", (xs[-1], ts[-1]), textcoords="offset points",
                  xytext=(0, 9), ha="center", color=c["t"], fontsize=11 * k, fontweight="bold")
    ax_t.legend(loc="upper left", facecolor=c["card"], edgecolor=c["border"],
                labelcolor=c["sub"], fontsize=9 * k)

    hlo = max(0, min(hs) - 4)
    htop = max(hs)
    hhi = htop + max(5.0, 0.3 * (htop - hlo))
    ax_h.fill_between(xs, hs, hlo, color=c["h"], alpha=0.15)
    ax_h.plot(xs, hs, color=c["h"], lw=2.2, marker="o", ms=3.5)
    ax_h.set_ylim(hlo, hhi)
    ax_h.set_xlim(x0, x1)
    ax_h.annotate(f"{hs[-1]} %", (xs[-1], hs[-1]), textcoords="offset points",
                  xytext=(0, 9), ha="center", color=c["h"], fontsize=11 * k, fontweight="bold")


class Dashboard:
    def __init__(self, st, theme="dark", interactive=False, send=None, figsize=(16, 9)):
        self.st = st
        self.c = c = THEMES[theme]
        self.send = send
        self.scale = 1.0
        self.static = []
        if interactive:
            import matplotlib.pyplot as plt
            self.fig = plt.figure(figsize=figsize, facecolor=c["bg"])
            try:
                self.fig.canvas.manager.set_window_title("Giám sát DHT11 - Arty A7-35T")
            except Exception:
                pass
        else:
            self.fig = Figure(figsize=figsize, facecolor=c["bg"])
        fig = self.fig
        w, h = fig.get_size_inches()
        self.scale = max(0.5, min(w / 16, h / 9))

        self._reg(fig.text(0.03, 0.953, "GIÁM SÁT NHIỆT ĐỘ - ĐỘ ẨM DHT11", color=c["text"],
                           fontweight="bold", va="center"), 20)
        self.sub = fig.text(0.03, 0.912, "", color=c["sub"], va="center")
        self._reg(self.sub, 10)
        self.badge = fig.text(0.97, 0.953, "", ha="right", va="center", fontweight="bold")
        self._reg(self.badge, 13)

        self.cards = []
        for i in range(5):
            x = 0.03 + i * (0.18 + 0.0125)
            self.cards.append(self._card(x, 0.745, 0.18, 0.145))

        self.ax_t = fig.add_axes([0.07, 0.465, 0.57, 0.245])
        self.ax_h = fig.add_axes([0.07, 0.185, 0.57, 0.245])
        self.ax_stat = fig.add_axes([0.68, 0.465, 0.29, 0.245])
        self.ax_log = fig.add_axes([0.68, 0.185, 0.29, 0.245])
        for ax in (self.ax_stat, self.ax_log):
            ax.set_xlim(0, 1)
            ax.set_ylim(0, 1)
            ax.axis("off")

        self.buttons = []
        if interactive:
            from matplotlib.widgets import Button
            specs = [("Dừng / Chạy", "S"), ("Đặt lại số thứ tự", "R"), ("Chu kỳ 2 s", "1"),
                     ("Chu kỳ 4 s", "2"), ("Chu kỳ 10 s", "3"), ("Xuất ảnh PNG", "X")]
            bw, gap = 0.14, 0.012
            for i, (label, code) in enumerate(specs):
                ax = fig.add_axes([0.07 + i * (bw + gap), 0.03, bw, 0.065])
                b = Button(ax, label, color=c["btn"], hovercolor=c["hover"])
                b.label.set_color(c["text"])
                self._reg(b.label, 11)
                b.on_clicked(lambda ev, kk=code: self._cmd(kk))
                self.buttons.append(b)
            fig.canvas.mpl_connect("resize_event", self._on_resize)
        self.apply_scale()

    def _reg(self, artist, base):
        entry = [artist, base]
        self.static.append(entry)
        return entry

    def apply_scale(self):
        for artist, base in self.static:
            artist.set_fontsize(max(5.5, base * self.scale))

    def _on_resize(self, ev):
        w, h = self.fig.get_size_inches()
        k = max(0.5, min(w / 16, h / 9))
        if abs(k - self.scale) > 0.02:
            self.scale = k
            self.apply_scale()
            self.refresh()
            self.fig.canvas.draw_idle()

    def _card(self, x, y, w, h):
        c = self.c
        ax = self.fig.add_axes([x, y, w, h])
        ax.set_xlim(0, 1)
        ax.set_ylim(0, 1)
        ax.axis("off")
        ax.add_patch(FancyBboxPatch((0.01, 0.03), 0.98, 0.94,
                                    boxstyle="round,pad=0,rounding_size=0.08",
                                    fc=c["card"], ec=c["border"], lw=1.2,
                                    transform=ax.transAxes))
        bar = Rectangle((0.01, 0.12), 0.022, 0.76, transform=ax.transAxes, color=c["border"])
        ax.add_patch(bar)
        cap = ax.text(0.09, 0.80, "", color=c["sub"], fontweight="bold", va="center")
        val = ax.text(0.09, 0.45, "", color=c["text"], fontweight="bold", va="center")
        sub = ax.text(0.09, 0.14, "", color=c["sub"], va="center")
        self._reg(cap, 10)
        val_ref = self._reg(val, 26)
        self._reg(sub, 9)
        return dict(bar=bar, cap=cap, val=val, sub=sub, val_ref=val_ref)

    def _set(self, card, cap, val, sub, col):
        card["cap"].set_text(cap)
        card["val"].set_text(val)
        card["val"].set_color(col)
        card["sub"].set_text(sub)
        card["bar"].set_color(col)

    def _cmd(self, code):
        st = self.st
        if code == "X":
            names = export_images(st)
            st.msg = "Đã lưu: " + ", ".join(names)
            st.msg_until = time.time() + 8
        else:
            if self.send:
                self.send(code.encode())
            if code == "S":
                st.running = not st.running
            elif code == "1":
                st.period = 2
            elif code == "2":
                st.period = 4
            elif code == "3":
                st.period = 10
        self.refresh()
        self.fig.canvas.draw_idle()

    def refresh(self):
        st, c = self.st, self.c
        now = time.time()
        if now < st.msg_until:
            self.sub.set_text(st.msg)
        else:
            self.sub.set_text(f"Arty A7-35T · UART {BAUD} 8N1 · cổng {st.port} · "
                              f"{time.strftime('%d/%m/%Y %H:%M:%S')}")
        if st.demo:
            self.badge.set_text("● DEMO - DỮ LIỆU GIẢ LẬP")
            self.badge.set_color(c["warn"])
        elif st.connected:
            self.badge.set_text("● ĐÃ KẾT NỐI")
            self.badge.set_color(c["ok"])
        else:
            self.badge.set_text("● MẤT KẾT NỐI")
            self.badge.set_color(c["bad"])

        last = st.last
        if last:
            seq, t, h, s = last
            tc = temp_color(t, st.thr, c)
            hc, hn = hum_info(h, c)
            sname, skey = STATUS.get(s, ("?", "bad"))
            self._set(self.cards[0], "NHIỆT ĐỘ", f"{t} °C",
                      f"Ngưỡng {st.thr} °C · " + ("CẢNH BÁO" if t >= st.thr else "bình thường"), tc)
            self._set(self.cards[1], "ĐỘ ẨM", f"{h} %", f"Mức: {hn}", hc)
            self._set(self.cards[2], "TRẠNG THÁI ĐỌC", sname,
                      f"Lần đọc cuối: {st.last_clock}", c[skey])
            tot = st.n_ok + st.n_err
            self._set(self.cards[3], "SỐ THỨ TỰ MẪU", f"#{seq:05d}",
                      f"Tốt {st.n_ok} · Lỗi {st.n_err} ({100 * st.n_err / tot:.0f}%)", c["h"])
        else:
            self._set(self.cards[0], "NHIỆT ĐỘ", "-- °C", f"Ngưỡng {st.thr} °C", c["sub"])
            self._set(self.cards[1], "ĐỘ ẨM", "-- %", "Mức: --", c["sub"])
            self._set(self.cards[2], "TRẠNG THÁI ĐỌC", "CHỜ", "Chưa có dữ liệu", c["sub"])
            self._set(self.cards[3], "SỐ THỨ TỰ MẪU", "#-----", "Tốt 0 · Lỗi 0", c["sub"])
        self._set(self.cards[4], "ĐIỀU KHIỂN",
                  "ĐANG CHẠY" if st.running else "TẠM DỪNG",
                  f"Chu kỳ lấy mẫu {st.period} s",
                  c["ok"] if st.running else c["warn"])
        ref = self.cards[4]["val_ref"]
        if ref[1] != 19:
            ref[1] = 19
            self.apply_scale()

        draw_charts(self.ax_t, self.ax_h, st, c, self.scale)
        self._panel_stats()
        self._panel_log()

    def _box(self, ax, title):
        c = self.c
        ax.clear()
        ax.set_xlim(0, 1)
        ax.set_ylim(0, 1)
        ax.axis("off")
        ax.add_patch(FancyBboxPatch((0.005, 0.01), 0.99, 0.98,
                                    boxstyle="round,pad=0,rounding_size=0.04",
                                    fc=c["card"], ec=c["border"], lw=1.2, transform=ax.transAxes))
        ax.text(0.04, 0.925, title, color=c["sub"], fontsize=10 * self.scale,
                fontweight="bold", va="center")

    def _panel_stats(self):
        st, c, ax, k = self.st, self.c, self.ax_stat, self.scale
        self._box(ax, "THỐNG KÊ")
        n = st.n_ok
        dash = "--"
        rows = [
            ("Nhiệt độ thấp nhất", f"{st.tmin} °C" if n else dash),
            ("Nhiệt độ trung bình", f"{st.tsum / n:.1f} °C" if n else dash),
            ("Nhiệt độ cao nhất", f"{st.tmax} °C" if n else dash),
            ("Độ ẩm thấp nhất", f"{st.hmin} %" if n else dash),
            ("Độ ẩm trung bình", f"{st.hsum / n:.1f} %" if n else dash),
            ("Độ ẩm cao nhất", f"{st.hmax} %" if n else dash),
            ("Số mẫu tốt", str(st.n_ok)),
            ("Số lần lỗi", str(st.n_err)),
            ("Thời gian chạy", time.strftime("%M:%S", time.gmtime(time.time() - st.t0))),
        ]
        for i, (key, v) in enumerate(rows):
            y = 0.805 - i * 0.087
            ax.text(0.04, y, key, color=c["text"], fontsize=10 * k, va="center")
            col = c["bad"] if (key == "Số lần lỗi" and st.n_err) else c["h"]
            ax.text(0.96, y, v, color=col, fontsize=10 * k, fontweight="bold",
                    va="center", ha="right")

    def _panel_log(self):
        st, c, ax, k = self.st, self.c, self.ax_log, self.scale
        self._box(ax, "NHẬT KÝ GẦN NHẤT")
        cols = [0.04, 0.19, 0.46, 0.60, 0.74]
        for x, name in zip(cols, ("#", "Giờ", "T(°C)", "H(%)", "Trạng thái")):
            ax.text(x, 0.82, name, color=c["sub"], fontsize=8.5 * k, fontweight="bold", va="center")
        for i, (seq, clk, t, h, s) in enumerate(st.log):
            y = 0.725 - i * 0.078
            sname, skey = STATUS.get(s, ("?", "bad"))
            col = c["text"] if s == 0 else c[skey]
            vals = (f"{seq:05d}", clk, f"{t}", f"{h}", sname)
            for x, v in zip(cols, vals):
                ax.text(x, y, v, color=col, fontsize=8.5 * k, va="center", family="monospace")


def export_images(st):
    stamp = time.strftime("%Y%m%d_%H%M%S")
    names = []
    for theme in ("light", "dark"):
        d = Dashboard(st, theme)
        d.refresh()
        name = f"dashboard_{theme}_{stamp}.png"
        d.fig.savefig(name, dpi=200, facecolor=d.fig.get_facecolor())
        names.append(name)
    c = THEMES["light"]
    fig = Figure(figsize=(11, 6.5), facecolor=c["bg"])
    ax_t = fig.add_subplot(211)
    ax_h = fig.add_subplot(212)
    draw_charts(ax_t, ax_h, st, c)
    fig.suptitle("Nhiệt độ và độ ẩm đo bằng DHT11 (Arty A7-35T, UART)",
                 color=c["text"], fontsize=14, fontweight="bold")
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    name = f"chart_light_{stamp}.png"
    fig.savefig(name, dpi=200, facecolor=fig.get_facecolor())
    names.append(name)
    return names


class RealLink:
    def __init__(self, port, baud):
        self.ser = serial.Serial(port, baud, timeout=0)
        self.buf = b""

    def poll(self):
        n = self.ser.in_waiting
        if n:
            self.buf += self.ser.read(n)
        out = []
        while b"\n" in self.buf:
            raw, self.buf = self.buf.split(b"\n", 1)
            out.append(raw.decode(errors="ignore").strip())
        return out

    def send(self, b):
        self.ser.write(b)

    def close(self):
        self.ser.close()


class DemoLink:
    def __init__(self):
        self.run = True
        self.period = 2
        self.seq = 0
        self.k = 0
        self.t = 28
        self.h = 60
        self.next = time.time() + 2

    def poll(self):
        out = []
        now = time.time()
        if self.run and now >= self.next:
            self.next = now + self.period
            self.k += 1
            if self.k % 11 == 0:
                s = 1
            elif self.k % 17 == 0:
                s = 2
            else:
                s = 0
                self.t = int(round(28 + 3.5 * math.sin(self.k / 5) + random.uniform(-0.4, 0.4)))
                self.h = int(round(62 + 8 * math.sin(self.k / 9 + 1) + random.uniform(-1, 1)))
            out.append(f"{self.seq:05d},{self.t:03d},{self.h:03d},{s}")
            self.seq = (self.seq + 1) & 0xFFFF
        return out

    def send(self, b):
        k = b.decode()
        if k == "S":
            self.run = not self.run
            self.next = time.time() + self.period
        elif k == "R":
            self.seq = 0
        elif k in "123":
            self.period = {"1": 2, "2": 4, "3": 10}[k]

    def close(self):
        pass


def parse(line):
    parts = line.split(",")
    if len(parts) != 4 or not all(p.isdigit() for p in parts):
        return None
    return tuple(int(p) for p in parts)


def main():
    import matplotlib.pyplot as plt
    plt.rcParams["keymap.save"] = []
    plt.rcParams["keymap.home"] = []

    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default=PORT)
    ap.add_argument("--baud", type=int, default=BAUD)
    ap.add_argument("--thr", type=int, default=30)
    ap.add_argument("--demo", action="store_true")
    args = ap.parse_args()

    st = State()
    st.port = args.port
    st.thr = args.thr
    st.demo = args.demo
    if args.demo:
        link = DemoLink()
    else:
        if serial is None:
            raise SystemExit("Chưa cài pyserial: py -m pip install pyserial")
        try:
            link = RealLink(args.port, args.baud)
        except Exception as e:
            raise SystemExit(f"Không mở được cổng {args.port}: {e}")
    st.connected = True

    prefix = "demo" if args.demo else "data"
    fname = time.strftime(f"{prefix}_%Y%m%d_%H%M%S.csv")
    fcsv = open(fname, "w", newline="")
    wr = csv.writer(fcsv)
    wr.writerow(["time_s", "seq", "temp_C", "humi_pct", "status"])

    dash = Dashboard(st, "dark", True, send=link.send)
    dash.refresh()
    last = {"t": 0.0}

    def tick():
        changed = False
        try:
            for line in link.poll():
                r = parse(line)
                if r:
                    st.add(*r)
                    wr.writerow([round(time.time() - st.t0, 1), *r])
                    fcsv.flush()
                    changed = True
        except Exception:
            if st.connected:
                st.connected = False
                changed = True
        if changed or time.time() - last["t"] >= 1:
            dash.refresh()
            dash.fig.canvas.draw_idle()
            last["t"] = time.time()

    timer = dash.fig.canvas.new_timer(interval=100)
    timer.add_callback(tick)
    timer.start()
    try:
        plt.show()
    finally:
        try:
            link.close()
        except Exception:
            pass
        fcsv.close()
        print("Đã lưu:", fname)


if __name__ == "__main__":
    main()
