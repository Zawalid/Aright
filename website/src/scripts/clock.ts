// The menu bar's clock.
const el = document.querySelector<HTMLTimeElement>('[data-clock]');
if (el) {
  const tick = () => {
    const now = new Date();
    const day = now.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short' }).replace(',', '');
    el.textContent = `${day}  ${now.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' })}`;
    el.dateTime = now.toISOString();
  };
  tick();
  setInterval(tick, 15_000);
}
