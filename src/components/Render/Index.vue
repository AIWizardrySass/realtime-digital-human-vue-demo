<template>
    <el-tabs v-model="activeKey" style="height: 60px;">
        <el-tab-pane label="文本驱动播报" name="text" />
        <el-tab-pane label="更多驱动方式示例" name="more" />
    </el-tabs>
    <TextRender
        v-if="activeKey === RENDER_KEY.TEXT"
        @render="handleRender"
        @updateApplySettings="handleUpdateApplySettings"
    />
    <RenderList v-else="activeKey === RENDER_KEY.MORE" @render="handleRender"/>
</template>

<script setup>
import {ref} from 'vue';
import {v4 as uuidV4} from 'uuid';
import TextRender from './TextRender.vue';
import RenderList from './RenderList.vue';
import {RENDER_KEY, STREAM_TEXT} from './constants';

const emit = defineEmits(['sendMessage', 'playStreamAudio', 'startRecordWithDuration', 'setRecordingRequestId', 'updateApplySettings']);
const activeKey = ref(RENDER_KEY.TEXT);

// 处理应用设置事件（AppId、AppKey、口播速度）
const handleUpdateApplySettings = (payload) => {
    emit('updateApplySettings', payload);
};

const handleRender = async (key, options = {}) => {
    const uuid = uuidV4();
    
    // 如果启用了录制，先触发录制，等待用户同意后再执行播报
    if (options?.enableRecord && options?.recordDuration > 0) {
        try {
            // 等待录制成功启动（用户同意屏幕共享）
            await new Promise((resolve, reject) => {
                const delay = options?.recordDelay || 2; // 默认延迟2秒
                emit('startRecordWithDuration', options.recordDuration, delay, resolve, reject);
            });
            // 录制成功启动后，继续执行播报
        } catch (error) {
            // 用户取消了录制，不执行播报
            console.log('用户取消了录制，播报已取消');
            return;
        }
    }
    
    switch (key) {
        case RENDER_KEY.TEXT:
            // 使用同一个 requestId，以便在驱动完成时识别
            const textRequestId = uuid;
            
            emit('sendMessage', {
                action: 'TEXT_RENDER',
                body: '<interrupt></interrupt>',
                requestId: textRequestId
            });
            emit('sendMessage', {
                action: 'TEXT_RENDER',
                body: options?.text,
                requestId: textRequestId  // 使用同一个 requestId
            });
            // 如果启用了录制，保存 requestId 以便在驱动完成时停止录制
            if (options?.enableRecord) {
                emit('setRecordingRequestId', textRequestId);
            }
            break;
        case RENDER_KEY.AUDIO:
            emit('sendMessage', {
                action: 'TEXT_RENDER',
                body: '<interrupt></interrupt>',
                requestId: uuid
            });
            break;
        case RENDER_KEY.STREAM:
            emit('sendMessage', {
                action: 'TEXT_RENDER',
                body: '<interrupt></interrupt>',
                requestId: uuid
            });
            // 一轮流式驱动requestId必须使用同一个requestId
            STREAM_TEXT.forEach((text, index) => {
                emit('sendMessage', {
                    action: 'TEXT_STREAM_RENDER',
                    body: JSON.stringify({
                        first: index === 0,
                        last: index === STREAM_TEXT.length - 1,
                        text: text,
                    }),
                    requestId: uuid
                });
            });
            break;
        case RENDER_KEY.STREAM_AUDIO:
            emit('playStreamAudio');
            break;
        case RENDER_KEY.INTERRPUT:
            // 打断数字人
            emit('sendMessage', {
                action: 'TEXT_RENDER',
                body: '<interrupt></interrupt>',
                requestId: uuid
            });
            break;
        default:
            break;
    }
};
</script>
<style>
.realtime-dh-input-render-container {
    min-height: 100%;
    display: flex;
    flex-direction: column;
}
</style>