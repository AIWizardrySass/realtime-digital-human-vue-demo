/// <reference types="vite/client" />

declare module 'uuid';

declare module '*.vue' {
  import type { DefineComponent } from 'vue'
  const component: DefineComponent<{}, {}, any>
  export default component
}

// 扩展 Window 接口以支持 webkitAudioContext
interface Window {
  webkitAudioContext?: typeof AudioContext;
}
