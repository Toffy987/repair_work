const DEMO = !SUPABASE_URL || !SUPABASE_KEY;
const db = DEMO ? null : supabase.createClient(SUPABASE_URL, SUPABASE_KEY);
const STATUS = ["รอดำเนินการ", "กำลังซ่อม", "รออะไหล่", "ซ่อมเสร็จ"];
const $ = id => document.getElementById(id);
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => "&#" + c.charCodeAt(0) + ";");
const day = d => new Date(d).toLocaleDateString("th-TH");
const load = () => JSON.parse(localStorage.getItem("repairs") || "[]");
const save = r => localStorage.setItem("repairs", JSON.stringify(r));
function check({ data, error }) {
  if (error) { alert("ฐานข้อมูลผิดพลาด: " + error.message); throw error; }
  return data;
}
const api = {
  async login(u, p) {
    if (DEMO) return (u === "admin" && p === "admin123") ? { username: u, role: "admin" }
      : (u === "tech" && p === "123456") ? { username: u, role: "tech" } : null;
    return check(await db.rpc("login", { p_username: u, p_password: p }))[0] || null;
  },
  async list() {
    if (DEMO) return load().reverse();
    return check(await db.from("repairs").select("*").order("id", { ascending: false }));
  },
  async get(id) { return (await this.list()).find(r => r.id == id); },
  async add(row) {
    if (DEMO) return save([...load(), { ...row, id: Date.now(), status: STATUS[0], note: "", created_at: new Date() }]);
    check(await db.from("repairs").insert(row));
  },
  async update(id, row) {
    if (DEMO) return save(load().map(r => r.id == id ? { ...r, ...row } : r));
    check(await db.from("repairs").update(row).eq("id", id));
  },
  async remove(id) {
    if (DEMO) return save(load().filter(r => r.id != id));
    check(await db.from("repairs").delete().eq("id", id));
  }
};
const user = JSON.parse(sessionStorage.getItem("user") || "null");
const page = location.pathname.split("/").pop() || "index.html";
if (page !== "index.html") {
  if (!user) location.replace("index.html");
  else {
    const links = [["dashboard", "ภาพรวม"], ["new", "แจ้งซ่อม"], ["list", "รายการซ่อม"]];
    if (user.role === "admin") links.push(["report", "รายงาน"]);
    document.body.insertAdjacentHTML("afterbegin", "<nav>" +
      links.map(([f, t]) => `<a href="${f}.html" class="${page === f + ".html" ? "on" : ""}">${t}</a>`).join("") +
      `<span>${esc(user.username)} (${esc(user.role)})</span><a href="#" id="out">ออกจากระบบ</a></nav>`);
    $("out").onclick = () => { sessionStorage.clear(); location.href = "index.html"; };
  }
}
if (DEMO) document.body.insertAdjacentHTML("afterbegin", '<div class="demo">โหมดสาธิต: ยังไม่ได้เชื่อมต่อ Supabase</div>');
const table = rows => rows.length ? "<table><tr><th>วันที่</th><th>อุปกรณ์</th><th>ห้อง</th><th>ผู้แจ้ง</th><th>สถานะ</th><th></th></tr>" +
  rows.map(r => `<tr><td>${day(r.created_at)}</td><td>${esc(r.device)}</td><td>${esc(r.room)}</td><td>${esc(r.reporter)}</td><td>${esc(r.status)}</td><td><a href="detail.html?id=${r.id}">ดู</a></td></tr>`).join("") + "</table>" : "ยังไม่มีข้อมูล";
const counts = rows => STATUS.map(s => `<div class="card">${s}<div class="num">${rows.filter(r => r.status === s).length}</div></div>`).join("");
