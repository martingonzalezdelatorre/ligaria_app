import { createApp } from 'vue'
import { createPinia } from 'pinia'
import App from './App.vue'
import router from './router'
import { iniciarI18n } from './i18n'
import './styles/main.css'

iniciarI18n().finally(() => createApp(App).use(createPinia()).use(router).mount('#app'))
