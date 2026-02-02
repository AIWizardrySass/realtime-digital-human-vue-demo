<template>
    <iframe
       id="digital-human-iframe"
       :src="iframeUrl"
       :style="aspectRatio"
       allow="autoplay"
   ></iframe>
</template>

<script>
import { computed } from 'vue';

export default {
   props: {
       appId: {
           type: String,
           default: ''
       },
       appKey: {
           type: String,
           default: ''
       },
       ttsSpeed: {
           type: Number,
           default: 5
       }
   },
   setup(props) {
       const CUSTOME_PARAMS = computed(() => {
           const params = {
                appId: props.appId ?? '',
                appKey: props.appKey ?? '',
                figureId: '366465',
                ttsPerson: null,
                initMode: 'noAudio',
                ttsSpeed: props.ttsSpeed || 5
           };
           console.log('Iframe CUSTOME_PARAMS:', params);
           return params;
       });

       const aspectRatio = computed(() => {
           const search = window.location.search;
           const params = new URLSearchParams(search);
           const resolutionWidth = params.get('resolutionWidth') || 1080;
           const resolutionHeight = params.get('resolutionHeight') || 1920;
           return {aspectRatio: +resolutionWidth / +resolutionHeight};
       });

       const iframeUrl = computed(() => {
           const search = window.location.search;
           const url = 'https://open.xiling.baidu.com/cloud/realtime';
           const params = new URLSearchParams();
           
           // 如果有 URL search 参数，先解析它们
           if (search.length > 0) {
               const searchParams = new URLSearchParams(search);
               searchParams.forEach((value, key) => {
                   params.append(key, value);
               });
           }
           
           // 添加或覆盖 CUSTOME_PARAMS 中的参数（包括 ttsSpeed）
           Object.entries(CUSTOME_PARAMS.value || {}).forEach(([key, value]) => {
               if (typeof value === 'string' || typeof value === 'number' || typeof value === 'boolean') {
                   params.set(key, String(value)); // 使用 set 而不是 append，确保覆盖已有参数
               }
           });
           
           const finalUrl = `${url}?${params.toString()}`;
           console.log('Iframe URL:', finalUrl);
           return finalUrl;
       });

       return {iframeUrl, aspectRatio};
   }
};
</script>