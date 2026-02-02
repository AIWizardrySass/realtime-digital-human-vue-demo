<template>
   <div className="realtime-dh-text-render-content">
        <el-input
            v-model="inputValue"
            type="textarea"
            placeholder="Please input"
            class="realtime-dh-text-render-input"
            :autosize="false"
        />
        <div class="realtime-dh-settings">
            <div class="settings-header">
                <span class="setting-title">播报设置</span>
                <el-button
                    type="primary"
                    size="small"
                    @click="handleApplySettings"
                    class="apply-settings-btn"
                >应用</el-button>
            </div>
            <div class="settings-block">
                <div class="settings-row">
                    <span class="settings-label">AppId：</span>
                    <el-input
                        v-model="appId"
                        placeholder="请输入 AppId"
                        size="small"
                        class="settings-input"
                        clearable
                    />
                </div>
                <div class="settings-row">
                    <span class="settings-label">AppKey：</span>
                    <el-input
                        v-model="appKey"
                        placeholder="请输入 AppKey"
                        size="small"
                        class="settings-input"
                        clearable
                    />
                </div>
                <div class="settings-row">
                    <span class="settings-label">口播速度：</span>
                    <el-input-number
                        v-model="ttsSpeed"
                        :min="1"
                        :max="15"
                        :step="1"
                        size="small"
                        class="settings-input-num"
                    />
                    <span class="settings-hint">（越大越快，默认5）</span>
                </div>
            </div>
            <div class="realtime-dh-record-settings">
                <el-checkbox v-model="enableRecord" class="record-checkbox">
                    录制视频
                </el-checkbox>
                <div v-if="enableRecord" class="record-settings-group">
                    <div class="record-duration-wrapper">
                        <span class="record-label">最大录制时长：</span>
                        <el-input-number
                            v-model="recordDuration"
                            :min="10"
                            :max="600"
                            :step="30"
                            size="small"
                            class="record-duration-input"
                        />
                        <span class="record-unit">秒</span>
                    </div>
                    <div class="record-delay-wrapper">
                        <span class="record-label">延迟保存时长：</span>
                        <el-input-number
                            v-model="recordDelay"
                            :min="0"
                            :max="10"
                            :step="0.5"
                            :precision="1"
                            size="small"
                            class="record-delay-input"
                        />
                        <span class="record-unit">秒</span>
                    </div>
                </div>
            </div>
        </div>
        <el-button
            type="primary"
            class="realtime-dh-text-render-btn"
            @click="handleClick"
        >开始播报</el-button>
    </div>
</template>

<script setup>
import {ref} from 'vue';
import {ElMessage} from 'element-plus';

const emit = defineEmits(['render', 'updateApplySettings']);

const inputValue = ref('曦灵数字人开放平台面向企业及个人开发者，提供高性能、易集成和多样化的数字人组件能力，' +
    '满足数字人形象定制、视频合成、交互对话、直播等应用需要，支持公有云调用与私有化部署。智能集成，轻松搞定，买数字人就选曦灵！');

// AppId / AppKey - 从 localStorage 读取，无默认值
const getStoredAppId = () => localStorage.getItem('appId') ?? '';
const getStoredAppKey = () => localStorage.getItem('appKey') ?? '';
const appId = ref(getStoredAppId());
const appKey = ref(getStoredAppKey());

// 口播速度设置 - 从 localStorage 读取
const getStoredTtsSpeed = () => {
    const stored = localStorage.getItem('ttsSpeed');
    return stored ? parseInt(stored, 10) : 5;
};
const ttsSpeed = ref(getStoredTtsSpeed()); // 默认速度5，范围1-15

// 录制相关
const enableRecord = ref(false);
const recordDuration = ref(300); // 默认5分钟（300秒）
const recordDelay = ref(2); // 默认延迟2秒保存

// 应用设置（AppId、AppKey、口播速度）
const handleApplySettings = () => {
    const id = (appId.value || '').trim();
    const key = (appKey.value || '').trim();
    if (!id || !key) {
        ElMessage({
            message: '请填写 AppId 和 AppKey',
            type: 'warning',
        });
        return;
    }
    localStorage.setItem('appId', id);
    localStorage.setItem('appKey', key);
    localStorage.setItem('ttsSpeed', String(ttsSpeed.value));
    emit('updateApplySettings', {
        appId: id,
        appKey: key,
        ttsSpeed: ttsSpeed.value,
    });
    ElMessage({
        message: '设置已应用，正在重新加载数字人',
        type: 'success',
    });
};

const handleClick = () => {
    const txt = inputValue.value.trim();
    if (!txt) {
        ElMessage({
            message: '请输入内容',
            type: 'warning',
        });
        return;
    }
    emit('render', 'text', {
        text: txt,
        ttsSpeed: ttsSpeed.value,
        enableRecord: enableRecord.value,
        recordDuration: recordDuration.value,
        recordDelay: recordDelay.value
    });
};
</script>

<style lang="css" scoped>
.realtime-dh-text-render-content {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
}

.realtime-dh-text-render-input {
    border-radius: 12px;
    margin-bottom: 16px;
    flex: 1;
    width: 100%;
}
.realtime-dh-text-render-input >>> .el-textarea__inner {
  width: 100%;
  height: 100%;
  resize: none; /* 可选：禁用右下角拉伸 */
  box-sizing: border-box;
}

/* 设置区域样式 */
.realtime-dh-settings {
    display: flex;
    flex-direction: column;
    gap: 12px;
    margin-bottom: 16px;
}

.settings-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 8px 4px 0 4px;
}

.setting-title {
    font-size: 14px;
    font-weight: 600;
    color: #303133;
}

.apply-settings-btn {
    min-width: 60px;
    height: 28px;
    padding: 0 16px;
    font-size: 12px;
}

.settings-block {
    display: flex;
    flex-direction: column;
    gap: 10px;
    padding: 12px 16px;
    background: #f5f7fa;
    border-radius: 8px;
}

.settings-row {
    display: flex;
    align-items: center;
    gap: 8px;
}

.settings-label {
    font-size: 14px;
    color: #606266;
    white-space: nowrap;
    min-width: 72px;
    text-align: right;
}

.settings-input {
    flex: 1;
    min-width: 0;
}

.settings-input-num {
    width: 100px;
}

.settings-hint {
    font-size: 12px;
    color: #909399;
    white-space: nowrap;
}

/* 录制设置样式 */
.realtime-dh-record-settings {
    display: flex;
    align-items: center;
    gap: 16px;
    padding: 12px 16px;
    background: #f5f7fa;
    border-radius: 8px;
}

.record-checkbox {
    flex-shrink: 0;
}

.record-settings-group {
    display: flex;
    flex-direction: column;
    gap: 12px;
    width: 100%;
}

.record-duration-wrapper,
.record-delay-wrapper {
    display: flex;
    align-items: center;
    gap: 8px;
}

.record-label {
    font-size: 14px;
    color: #606266;
    white-space: nowrap;
}

.record-duration-input,
.record-delay-input {
    width: 100px;
}

.record-unit {
    font-size: 14px;
    color: #606266;
}

.realtime-dh-text-render-btn {
    width: 240px;
    margin: 0 auto;
}

.realtime-dh-text-render-btn:hover {
    background: #2468F2;
}
</style>