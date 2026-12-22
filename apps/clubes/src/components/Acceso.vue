<script setup lang="ts">
import { CalendarCheck, Check, Trophy } from 'lucide-vue-next'
import Marca from './Marca.vue'
defineProps<{ titulo: string; subtitulo: string }>()
</script>
<template>
  <main class="acceso">
    <aside class="lado">
      <!-- líneas de pista -->
      <svg class="pista" viewBox="0 0 400 600" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
        <rect x="40" y="40" width="320" height="520" rx="6" />
        <line x1="40" y1="300" x2="360" y2="300" />
        <line x1="200" y1="170" x2="200" y2="430" />
        <line x1="40" y1="170" x2="360" y2="170" />
        <line x1="40" y1="430" x2="360" y2="430" />
      </svg>
      <i class="orbe o1"></i><i class="orbe o2"></i>

      <div class="lado-in">
        <div class="marca-lado">
          <span class="logo"><Trophy :size="20" :stroke-width="2.4" /></span>
          <span>Ligaria Clubes</span>
        </div>

        <div class="textos">
          <span class="etiqueta">Gestión de clubes deportivos</span>
          <h2>Tu club, <em>siempre lleno</em> y bien organizado.</h2>
          <p>Pistas, reservas y jugadores en un único panel. Sin llamadas ni hojas de cálculo.</p>
        </div>

        <!-- tarjeta de ejemplo -->
        <div class="maqueta">
          <div class="mq-cab">
            <span class="mq-ico"><CalendarCheck :size="18" /></span>
            <div class="grow">
              <strong>Pista 3 · Pádel</strong>
              <small>Hoy · 19:00 – 20:30</small>
            </div>
            <span class="mq-ok"><Check :size="13" :stroke-width="3" /> Confirmada</span>
          </div>
          <div class="mq-barra"><i style="width: 82%"></i></div>
          <div class="mq-pie"><span>Ocupación de hoy</span><b>82%</b></div>
        </div>
        <div class="maqueta m2">
          <span class="av">MG</span><span class="av a2">LR</span><span class="av a3">+6</span>
          <small>8 jugadores se han unido esta semana</small>
        </div>
      </div>
    </aside>

    <section class="panel">
      <div class="marca-movil"><Marca /></div>
      <div class="caja aparece">
        <div class="cab">
          <h1>{{ titulo }}</h1>
          <p class="sub">{{ subtitulo }}</p>
        </div>
        <slot />
      </div>
      <p class="legal">© Ligaria · Pádel, tenis y pickleball</p>
    </section>
  </main>
</template>
<style scoped>
.acceso { min-height: 100%; display: grid; grid-template-columns: minmax(0, 1.05fr) minmax(0, 1fr); background: var(--fondo); }

/* ── panel de marca ── */
.lado { position: relative; overflow: hidden; display: flex; align-items: center; justify-content: center; padding: 56px; color: #fff;
  background: radial-gradient(120% 90% at 0% 0%, #2f6bed 0%, rgba(47, 107, 237, 0) 55%), linear-gradient(155deg, #1d4ed8 0%, #1e3a9f 55%, #172554 100%); }
.pista { position: absolute; right: -80px; bottom: -60px; width: 420px; color: rgba(255, 255, 255, .09); transform: rotate(-12deg); }
.orbe { position: absolute; border-radius: 50%; filter: blur(2px); }
.o1 { width: 340px; height: 340px; right: -120px; top: -110px; background: rgba(255, 255, 255, .06); }
.o2 { width: 280px; height: 280px; left: -100px; bottom: -110px; background: rgba(240, 104, 58, .16); filter: blur(40px); }

.lado-in { position: relative; z-index: 1; width: min(100%, 470px); display: flex; flex-direction: column; gap: 30px; }
.marca-lado { display: flex; align-items: center; gap: 12px; font-weight: 800; font-size: 17px; letter-spacing: -.02em; }
.logo { width: 40px; height: 40px; border-radius: 12px; display: grid; place-items: center; background: rgba(255, 255, 255, .16); border: 1px solid rgba(255, 255, 255, .22); }
.textos { display: flex; flex-direction: column; gap: 14px; }
.etiqueta { align-self: flex-start; padding: 5px 12px; border-radius: 999px; font-size: 12px; font-weight: 700; letter-spacing: .03em;
  background: rgba(255, 255, 255, .12); border: 1px solid rgba(255, 255, 255, .2); }
.lado h2 { color: #fff; font-size: clamp(30px, 3.2vw, 44px); font-weight: 900; letter-spacing: -.045em; line-height: 1.05; }
.lado h2 em { font-style: normal; background: linear-gradient(90deg, #dbeafe, #93c5fd); -webkit-background-clip: text; background-clip: text; color: transparent; }
.lado p { color: rgba(255, 255, 255, .85); font-size: 15.5px; max-width: 400px; }

/* tarjetas de cristal */
.maqueta { padding: 16px 18px; border-radius: 20px; background: rgba(255, 255, 255, .11); border: 1px solid rgba(255, 255, 255, .2);
  backdrop-filter: blur(14px); box-shadow: 0 18px 40px rgba(0, 0, 0, .22); display: flex; flex-direction: column; gap: 12px; }
.mq-cab { display: flex; align-items: center; gap: 12px; }
.mq-cab strong { display: block; font-size: 14.5px; }
.mq-cab small { color: rgba(255, 255, 255, .7); font-size: 12.5px; }
.mq-ico { width: 38px; height: 38px; border-radius: 12px; display: grid; place-items: center; background: #fff; color: var(--lima); }
.mq-ok { display: inline-flex; align-items: center; gap: 4px; padding: 4px 10px; border-radius: 999px; font-size: 11.5px; font-weight: 800; background: rgba(123, 224, 176, .2); color: #b9f3d6; }
.mq-barra { height: 7px; border-radius: 99px; background: rgba(255, 255, 255, .16); overflow: hidden; }
.mq-barra i { display: block; height: 100%; border-radius: 99px; background: linear-gradient(90deg, #93c5fd, #fff); }
.mq-pie { display: flex; justify-content: space-between; font-size: 12.5px; color: rgba(255, 255, 255, .75); }
.mq-pie b { color: #fff; }
.maqueta.m2 { flex-direction: row; align-items: center; gap: 0; width: fit-content; padding: 10px 18px 10px 12px; margin-left: 36px; }
.m2 small { margin-left: 12px; font-size: 12.5px; color: rgba(255, 255, 255, .85); }
.av { width: 30px; height: 30px; border-radius: 50%; display: grid; place-items: center; font-size: 11px; font-weight: 800; color: var(--lima); background: #dbeafe; border: 2px solid #1e3a9f; margin-left: -8px; }
.av:first-child { margin-left: 0; }
.av.a2 { background: #ffd9c9; color: #b94a22; }
.av.a3 { background: #fff; }

/* ── formulario ── */
.panel { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 24px; padding: 32px 24px; }
.caja { width: min(100%, 420px); display: flex; flex-direction: column; gap: 24px; background: var(--cristal); border-radius: 26px; padding: 36px 32px;
  box-shadow: 0 24px 60px rgba(15, 23, 42, .12), 0 2px 6px rgba(15, 23, 42, .05); }
.cab { display: flex; flex-direction: column; gap: 8px; }
.legal { position: absolute; bottom: 20px; font-size: 12px; color: var(--texto-3); }
.marca-movil { display: none; }

@media (max-width: 900px) {
  .acceso { grid-template-columns: 1fr; }
  .lado { display: none; }
  .marca-movil { display: block; }
  .caja { padding: 28px 22px; }
  .legal { position: static; }
}
</style>
