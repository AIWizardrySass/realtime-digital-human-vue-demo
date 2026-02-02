<template>
    <div class="realtime-dh-wrapper">
        <div class="realtime-dh-inner">
            <div class="realtime-dh-left-wrapper">
                <InputRender
                    @sendMessage="sendMessage"
                    @playAudio="playAudio"
                    @playStreamAudio="playStreamAudio"
                    @startRecordWithDuration="startRecordWithDuration"
                    @setRecordingRequestId="setRecordingRequestId"
                    @updateApplySettings="handleApplySettings"
                />
            </div>
            <div class="realtime-dh-right-wrapper">
                <div class="realtime-dh-right-inner" ref="pageContainerRef">
                    <Iframe
                        v-if="showHuman"
                        :key="`iframe-${appId}-${appKey}-${ttsSpeed}`"
                        :appId="appId"
                        :appKey="appKey"
                        :ttsSpeed="ttsSpeed"
                    ></Iframe>
                    <div
                        v-if="showTimeoutTip && showHuman"
                        class="realtime-dh-right-tip"
                        @click="playWelcome"
                    >长时间无交互，数字人马上消失了，点我一下，进行交互</div>
                    <div class="dh-realtime-right-top-box">
                        <div 
                            class="dh-realtime-svg-wrapper record-btn" 
                            :class="{ 'recording': isRecording }"
                            @click="toggleRecording"
                            :title="isRecording ? '停止录制' : '开始录制'"
                        >
                            <div v-if="isRecording" class="record-indicator"></div>
                            <svg v-else class="record-icon" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                <circle cx="12" cy="12" r="8" fill="#FF4444"/>
                            </svg>
                        </div>
                        <div class="dh-realtime-svg-wrapper" @click="handleMute">
                            <img :src="videoIsMuted ? MutedSvg : VoiceSvg" class="mute-icon" />
                        </div>
                        <el-dropdown>
                            <div class="dh-realtime-svg-wrapper">
                                <img :src="HumanSvg" class="setting-icon" />
                            </div>
                            <template #dropdown>
                                <el-dropdown-menu>
                                    <el-dropdown-item key="reload" @click="handleMountHuman">重载数字人</el-dropdown-item>
                                    <el-dropdown-item key="remove" @click="handleUnmountHuman">卸载数字人</el-dropdown-item>
                                </el-dropdown-menu>
                            </template>
                        </el-dropdown>
                    </div>
                    <!-- 录制时间显示 -->
                    <div v-if="isRecording" class="recording-time">
                        <span class="recording-dot"></span>
                        <template v-if="targetDuration > 0">
                            录制中 {{ formatRecordingTime(recordingTime) }} / {{ formatRecordingTime(targetDuration) }}
                        </template>
                        <template v-else>
                            录制中 {{ formatRecordingTime(recordingTime) }}
                        </template>
                    </div>
                </div>
            </div>
        </div>
    </div>
</template>

<script setup>
import {computed, onMounted, onUnmounted, ref, watch} from 'vue';
import DHIframe from '@bddh/starling-dhiframe';

import VoiceSvg from '@/assets/voice.svg';
import MutedSvg from '@/assets/muted.svg';
import HumanSvg from '@/assets/human.svg';

import InputRender from './components/Render/Index.vue';
import Iframe from './components/Iframe/Index.vue';
import useAudioRender from './hooks/useAudioRender';
import {checkPlayUnMute} from './utils/audioUtils';
import {v4 as uuidV4} from 'uuid';

const ReadyState = {
    UNINSTANTIATED: -1,
    CONNECTING: 0,
    OPEN: 1,
    CLOSING: 2,
    CLOSED: 3
};
const dhIframe = new DHIframe('digital-human-iframe');
const realTimeVideoReady = ref(false);
const wsConnected = ref(false);
const videoIsMuted = ref(false);
const commandId = ref(uuidV4());
const checkOver = ref(false);
const showTimeoutTip = ref(false);
const showLoadingPage = ref(false);
const showHuman = ref(true);

// AppId / AppKey - 从 localStorage 读取，无默认值
const getStoredAppId = () => localStorage.getItem('appId') ?? '';
const getStoredAppKey = () => localStorage.getItem('appKey') ?? '';
const appId = ref(getStoredAppId());
const appKey = ref(getStoredAppKey());

// TTS 速度设置 - 从 localStorage 读取
const getStoredTtsSpeed = () => {
    const stored = localStorage.getItem('ttsSpeed');
    return stored ? parseInt(stored, 10) : 5;
};
const ttsSpeed = ref(getStoredTtsSpeed()); // 默认速度5，范围1-15

// 录制相关状态
const pageContainerRef = ref(null);
const isRecording = ref(false);
const recordingTime = ref(0);
const targetDuration = ref(0); // 目标录制时长（秒）
const waitForRenderFinish = ref(false); // 是否等待驱动完成才停止录制
const recordingRequestId = ref(null); // 录制关联的播报 requestId
const recordDelaySeconds = ref(2); // 延迟保存时长（秒），默认2秒
let mediaRecorder = null;
let recordedChunks = [];
let recordingTimer = null;
let mediaStream = null;
let autoStopTimer = null; // 自动停止录制的计时器
let currentFileExtension = 'webm'; // 当前录制使用的文件格式

// 录制目标元素ID（可配置）
const RECORD_TARGET_ID = 'digital-human-iframe';

// 格式化录制时间
const formatRecordingTime = (seconds) => {
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
};

// 开始录制
const startRecording = async () => {
    const targetElement = document.getElementById(RECORD_TARGET_ID);
    if (!targetElement) {
        throw new Error(`未找到目标元素: ${RECORD_TARGET_ID}`);
    }

    console.log('正在请求屏幕共享权限...');

        // 尝试使用完整配置（包含当前标签页）- 高清配置
        // 注意：getDisplayMedia 不支持 min 约束，只支持 ideal 和 max
        const fullOptions = {
            video: {
                width: { 
                    ideal: 2560,  // 2K 分辨率
                    max: 3840     // 4K 分辨率（如果支持）
                },
                height: { 
                    ideal: 1440,  // 2K 分辨率
                    max: 2160     // 4K 分辨率（如果支持）
                },
                frameRate: { 
                    ideal: 60,    // 60fps 更流畅
                    max: 60
                }
            },
            audio: true,
            preferCurrentTab: true,           // 优先当前标签页
            selfBrowserSurface: 'include',    // 在列表中包含当前标签页
            surfaceSwitching: 'exclude',      // 录制时不允许切换
            systemAudio: 'include'            // 包含系统音频
        };

        try {
            mediaStream = await navigator.mediaDevices.getDisplayMedia(fullOptions);
        } catch (e) {
            console.warn('完整选项失败，尝试基本选项:', e);
            // 降级到基本配置（仍然保持高清）
            const basicOptions = {
                video: {
                    width: { 
                        ideal: 2560,
                        max: 3840
                    },
                    height: { 
                        ideal: 1440,
                        max: 2160
                    },
                    frameRate: { 
                        ideal: 60,
                        max: 60
                    }
                },
                audio: true
            };
            try {
                mediaStream = await navigator.mediaDevices.getDisplayMedia(basicOptions);
            } catch (e2) {
                console.warn('带音频失败，尝试仅视频:', e2);
                basicOptions.audio = false;
                mediaStream = await navigator.mediaDevices.getDisplayMedia(basicOptions);
            }
        }

        console.log('屏幕共享已获取，视频轨道数:', mediaStream.getVideoTracks().length);
        console.log('音频轨道数:', mediaStream.getAudioTracks().length);

        const videoTrack = mediaStream.getVideoTracks()[0];
        if (!videoTrack) {
            throw new Error('没有获取到视频轨道');
        }

        console.log('视频轨道设置:', videoTrack.getSettings());

        // 尝试使用 Region Capture API 裁剪到目标元素
        let cropApplied = false;
        
        // 方法1: Region Capture API (Chrome 104+)
        if ('CropTarget' in window) {
            try {
                console.log('尝试使用 Region Capture API...');
                const cropTarget = await CropTarget.fromElement(targetElement);
                await videoTrack.cropTo(cropTarget);
                cropApplied = true;
                console.log('✓ Region Capture API 成功，已裁剪到目标元素');
            } catch (e) {
                console.warn('Region Capture API 失败:', e.message);
            }
        }

        // 方法2: Element Capture API (Chrome 121+) - 作为备选
        if (!cropApplied && 'RestrictionTarget' in window) {
            try {
                console.log('尝试使用 Element Capture API...');
                const restrictionTarget = await RestrictionTarget.fromElement(targetElement);
                await videoTrack.restrictTo(restrictionTarget);
                cropApplied = true;
                console.log('✓ Element Capture API 成功，已限制到目标元素');
            } catch (e) {
                console.warn('Element Capture API 失败:', e.message);
            }
        }

        if (!cropApplied) {
            console.warn('⚠ 浏览器不支持元素级录制，将录制整个屏幕/标签页');
            console.warn('要支持元素级录制，请使用 Chrome 104+ 并选择"Chrome 标签页"');
        }

        recordedChunks = [];
        
        // 检查支持的 MIME 类型，仅使用 WebM 格式
        let mimeType = 'video/webm';
        
        // 优先尝试高质量 WebM 编码格式
        // VP9 质量最好，VP8 作为备选
        const webmTypes = [
            'video/webm;codecs=vp9,opus',  // VP9 + Opus（最佳质量）
            'video/webm;codecs=vp9',       // VP9
            'video/webm;codecs=vp8,opus', // VP8 + Opus
            'video/webm;codecs=vp8',       // VP8
            'video/webm'                   // 基础 WebM
        ];
        
        // 选择最佳支持的 WebM 编码格式
        for (const type of webmTypes) {
            if (MediaRecorder.isTypeSupported(type)) {
                mimeType = type;
                break;
            }
        }
        
        console.log('使用的 MIME 类型:', mimeType);
        currentFileExtension = 'webm'; // 固定使用 webm 格式

        // 根据分辨率动态调整比特率
        const videoSettings = videoTrack.getSettings();
        const actualWidth = videoSettings.width || 1920;
        const actualHeight = videoSettings.height || 1080;
        const pixels = actualWidth * actualHeight;
        
        // 根据分辨率计算合适的比特率
        // 1080p: 5 Mbps, 1440p: 8 Mbps, 2160p: 15 Mbps
        let videoBitsPerSecond;
        if (pixels >= 3840 * 2160) {
            videoBitsPerSecond = 15000000; // 4K: 15 Mbps
        } else if (pixels >= 2560 * 1440) {
            videoBitsPerSecond = 8000000;  // 2K: 8 Mbps
        } else if (pixels >= 1920 * 1080) {
            videoBitsPerSecond = 5000000;  // 1080p: 5 Mbps
        } else {
            videoBitsPerSecond = 3000000;  // 720p: 3 Mbps
        }
        
        console.log(`视频分辨率: ${actualWidth}x${actualHeight}, 比特率: ${videoBitsPerSecond / 1000000} Mbps`);

        mediaRecorder = new MediaRecorder(mediaStream, {
            mimeType,
            videoBitsPerSecond: videoBitsPerSecond,
            audioBitsPerSecond: 128000  // 音频比特率 128 kbps
        });

        console.log('MediaRecorder 状态:', mediaRecorder.state);

        mediaRecorder.ondataavailable = (event) => {
            console.log('收到数据块，大小:', event.data.size, 'bytes');
            if (event.data.size > 0) {
                recordedChunks.push(event.data);
                console.log('当前数据块总数:', recordedChunks.length);
            }
        };

        mediaRecorder.onstop = () => {
            console.log('MediaRecorder 已停止，数据块数量:', recordedChunks.length);
            saveRecording();
        };

        mediaRecorder.onerror = (event) => {
            console.error('MediaRecorder 错误:', event);
            alert('录制过程中发生错误');
            stopRecording();
        };

        mediaRecorder.onstart = () => {
            console.log('MediaRecorder 已开始录制');
        };

        // 监听用户停止共享
        videoTrack.onended = () => {
            console.log('用户停止了屏幕共享');
            if (isRecording.value) {
                stopRecording();
            }
        };

        // 使用较短的时间间隔收集数据，确保不会丢失
        mediaRecorder.start(500); // 每500ms收集一次数据
        isRecording.value = true;
        recordingTime.value = 0;

        // 开始计时
        recordingTimer = setInterval(() => {
            recordingTime.value++;
        }, 1000);

        console.log(`录制已开始，目标元素: ${RECORD_TARGET_ID}`);
};

// 延迟停止录制（在驱动完成时使用）
const stopRecordingWithDelay = () => {
    if (!isRecording.value || !waitForRenderFinish.value) {
        return;
    }

    const delay = recordDelaySeconds.value * 1000; // 转换为毫秒
    console.log(`驱动完成，将在 ${recordDelaySeconds.value} 秒后停止录制并保存`);
    
    // 清除之前的自动停止计时器
    if (autoStopTimer) {
        clearTimeout(autoStopTimer);
    }

    // 设置延迟停止
    autoStopTimer = setTimeout(() => {
        if (isRecording.value && waitForRenderFinish.value) {
            console.log(`延迟 ${recordDelaySeconds.value} 秒后，停止录制`);
            waitForRenderFinish.value = false;
            stopRecording();
            autoStopTimer = null;
        }
    }, delay);
};

// 停止录制
const stopRecording = () => {
    // 清理自动停止计时器
    if (autoStopTimer) {
        clearTimeout(autoStopTimer);
        autoStopTimer = null;
    }

    // 停止录制时间计时器
    if (recordingTimer) {
        clearInterval(recordingTimer);
        recordingTimer = null;
    }

    // 重置录制相关标志
    isRecording.value = false;
    targetDuration.value = 0;
    waitForRenderFinish.value = false;
    recordingRequestId.value = null;

    if (mediaRecorder && mediaRecorder.state !== 'inactive') {
        // 先请求所有待处理的数据
        mediaRecorder.requestData();
        // 然后停止录制，这会触发 onstop 回调
        mediaRecorder.stop();
        console.log('录制已停止，等待保存...');
    } else {
        // 如果 mediaRecorder 已经停止，直接清理
        cleanupMediaStream();
    }
};

// 清理媒体流
const cleanupMediaStream = () => {
    if (mediaStream) {
        mediaStream.getTracks().forEach(track => track.stop());
        mediaStream = null;
    }
};

// 保存录制的视频
const saveRecording = () => {
    console.log('saveRecording 被调用，数据块数量:', recordedChunks.length);
    
    if (recordedChunks.length === 0) {
        console.warn('没有录制数据');
        alert('录制失败：没有捕获到数据，请确保录制时间超过1秒');
        cleanupMediaStream();
        return;
    }

    try {
        // 使用 WebM 格式
        const blob = new Blob(recordedChunks, { type: 'video/webm' });
        console.log('视频 Blob 大小:', blob.size, 'bytes');
        
        if (blob.size === 0) {
            alert('录制失败：视频文件为空');
            cleanupMediaStream();
            return;
        }

        const url = URL.createObjectURL(blob);
        
        // 创建下载链接
        const a = document.createElement('a');
        a.style.display = 'none';
        a.href = url;
        const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
        const filename = `digital-human-recording-${timestamp}.${currentFileExtension}`;
        a.download = filename;
        
        document.body.appendChild(a);
        a.click();
        
        // 延迟移除和释放资源，确保下载开始
        setTimeout(() => {
            document.body.removeChild(a);
            URL.revokeObjectURL(url);
            console.log('视频已保存:', filename);
        }, 100);
        
        recordedChunks = [];
    } catch (error) {
        console.error('保存视频失败:', error);
        alert('保存视频失败: ' + error.message);
    } finally {
        cleanupMediaStream();
    }
};

// 切换录制状态
const toggleRecording = () => {
    if (isRecording.value) {
        stopRecording();
    } else {
        startRecording();
    }
};

// 按指定时长录制（从播报按钮触发）
const startRecordWithDuration = async (duration, delay, resolve, reject) => {
    if (isRecording.value) {
        console.log('已在录制中，忽略新的录制请求');
        if (reject) reject(new Error('已在录制中'));
        return;
    }

    // 设置延迟保存时长（默认2秒）
    recordDelaySeconds.value = delay || 2;
    console.log(`开始录制，等待驱动完成事件停止（最大录制时长: ${duration} 秒，延迟保存: ${recordDelaySeconds.value} 秒）`);
    targetDuration.value = duration;
    waitForRenderFinish.value = true; // 设置为等待驱动完成
    recordingRequestId.value = null; // 将在播报时设置

    try {
        // 开始录制，等待用户同意屏幕共享
        await startRecording();

        // 如果录制成功启动
        if (isRecording.value) {
            // 清除之前的计时器（如果有）
            if (autoStopTimer) {
                clearTimeout(autoStopTimer);
            }

            // 设置最大录制时长保护（防止驱动完成事件未触发）
            autoStopTimer = setTimeout(() => {
                if (isRecording.value && waitForRenderFinish.value) {
                    console.log(`达到最大录制时长 ${duration} 秒（${Math.floor(duration / 60)} 分钟），自动停止（驱动完成事件可能未触发）`);
                    waitForRenderFinish.value = false;
                    stopRecording();
                    autoStopTimer = null;
                }
            }, duration * 1000);

            // 录制成功启动，调用 resolve 继续执行播报
            if (resolve) {
                resolve();
            }
        } else {
            // 录制未成功启动
            waitForRenderFinish.value = false;
            if (reject) {
                reject(new Error('录制未成功启动'));
            }
        }
    } catch (error) {
        console.error('录制启动失败:', error);
        waitForRenderFinish.value = false;
        // 用户取消了屏幕共享或发生错误
        if (reject) {
            reject(error);
        }
    }
};

const { playAudio, playStreamAudio } = useAudioRender(dhIframe);
// 重新加载
const handleMountHuman = () => {
    if (showHuman.value) {
        // 如果是加载的，需要先卸载
        showHuman.value = false;
        setTimeout(() => showHuman.value = true, 500);
    } else {
        showHuman.value = true;
    }
};
// 卸载
const handleUnmountHuman = () => {
    showHuman.value = false;
};
// 设置录制关联的 requestId
const setRecordingRequestId = (requestId) => {
    if (isRecording.value && waitForRenderFinish.value) {
        recordingRequestId.value = requestId;
        console.log(`设置录制关联的 requestId: ${requestId}`);
    }
};

// 应用设置（AppId、AppKey、口播速度）
const handleApplySettings = (payload) => {
    if (payload.appId != null) appId.value = payload.appId;
    if (payload.appKey != null) appKey.value = payload.appKey;
    if (payload.ttsSpeed != null) ttsSpeed.value = payload.ttsSpeed;
    console.log('应用设置已更新，重新加载 iframe');
    if (showHuman.value) {
        handleMountHuman();
    }
};

// 发送消息
const sendMessage = (msg) => {
    dhIframe.sendMessage(msg, ({action, requestId, body}) => {
        console.log(`action: ${action}, requestId: ${requestId}, body: ${body}`);
        
        // 检查是否是录制关联的播报完成
        if (action === 'FINISHED' && isRecording.value && waitForRenderFinish.value && recordingRequestId.value === requestId) {
            console.info(`录制关联的播报完成（回调）, 驱动id为${requestId}`);
            stopRecordingWithDelay();
        }
        // if (action === 'RENDER_START') {
        //     console.log('数字人收到驱动后，驱动开始');
        // }
        // else if (action === 'FINISHED') {
        //     console.info(`textRender回调数字人驱动完成, 驱动id为${requestId}`);
        //     // 解开注释可以进行持续播报
        //     dhIframe.sendMessage({action:'TEXT_RENDER', body: '这是第n+1句话。'});
        //     showTimeoutTip.value = false;
        // }
        // else if (action === 'RENDER_ERROR') {
        //     console.log('文本驱动错误');
        // }
        // else if (action === 'RENDER_INTERRUPTED') {
        //     console.log('数字人驱动被打断');
        // }
        // else if (action === 'DOWN_SUBTITLE') {
        //     console.log('播报内容:', body);
        // }
    });
};
// mute
const handleMute = () => {
    const value = !videoIsMuted.value;
    dhIframe.sendCommand({
        subType: 'muteAudio',
        subContent: value
    });

    // sendCommand是异步的，建议等待1-2s后再进行文本驱动。
    setTimeout(() => {
        videoIsMuted.value = value;
    }, 100);
};
// 消息监听
const onMessage = (msg) => {
    if (msg.origin === 'https://open.xiling.baidu.com') {
        const { type, content } = msg.data;
        switch (type) {
            case 'rtcState':
                if (content.action === 'remoteVideoConnected') {
                    realTimeVideoReady.value = true;
                }
                if (content.action === 'localVideoMuted' && content.body) {
                    videoIsMuted.value = true;
                }
                break;
            case 'wsState':
                if (content.readyState === ReadyState.OPEN) {
                    wsConnected.value = true;
                } else if (content.readyState === ReadyState.CLOSED || content.readyState === ReadyState.CLOSING) {
                    wsConnected.value = false;
                }
                break;
            case 'msg':
                const { action, requestId } = content;
                if (requestId === commandId.value && action === 'FINISHED') {
                    console.info(`数字人驱动完成, 驱动id为${requestId}`);
                    showTimeoutTip.value = false;
                } else if (action === 'FINISHED') {
                    // 检查是否是录制关联的播报完成
                    if (isRecording.value && waitForRenderFinish.value && recordingRequestId.value === requestId) {
                        console.info(`录制关联的播报完成, 驱动id为${requestId}`);
                        stopRecordingWithDelay();
                    }
                } else if (action === 'DISCONNECT_ALERT') {
                    showTimeoutTip.value = true;
                } else if (action === 'TIMEOUT_EXIT') {
                    showHuman.value = false;
                }
                break;
            default:
                break;
        }
    }
};
watch(
    [realTimeVideoReady, wsConnected, checkOver, videoIsMuted],
    ([newRealTimeVideoReady, newWsConnected, newCheckOver, newVideoIsMuted]) => {
        console.log('checkOver', newCheckOver, 'videoIsMuted', newVideoIsMuted);
        if (newRealTimeVideoReady && newWsConnected && newCheckOver && !newVideoIsMuted) {
            dhIframe.sendMessage({
                action: 'TEXT_RENDER',
                body: '这是我的开场白自我介绍，我是数字人',
                requestId: commandId.value
            }, ({action, requestId}) => {
                console.log(`action: ${action}`);
                // 检查是否是录制关联的播报完成
                if (action === 'FINISHED' && isRecording.value && waitForRenderFinish.value && recordingRequestId.value === requestId) {
                    console.info(`录制关联的播报完成（开场白）, 驱动id为${requestId}`);
                    stopRecordingWithDelay();
                }
                // 此处可以监听驱动完成事件，进行下一次播报等操作
                // if (action === 'FINISHED') {
                //     console.info(`数字人驱动完成`);
                //     dhIframe.sendMessage({action:'TEXT_RENDER', body: '默认开场白结束，后面可以添加更多播报内容。'})
                // }
            });
        }
    }
);
onMounted(async () => {
    // 检测是否静音
    const result = await checkPlayUnMute(); // 500ms左右
    console.log('result', result);
    videoIsMuted.value = !result;
    checkOver.value = true;
    dhIframe.registerMessageReceived(onMessage);
    
    // 初始化时从 localStorage 读取设置并应用
    const storedAppId = getStoredAppId();
    const storedAppKey = getStoredAppKey();
    const storedSpeed = getStoredTtsSpeed();
    if (storedAppId !== appId.value) appId.value = storedAppId;
    if (storedAppKey !== appKey.value) appKey.value = storedAppKey;
    if (storedSpeed !== ttsSpeed.value) ttsSpeed.value = storedSpeed;
});

onUnmounted(() => {
    dhIframe.removeMessageReceived(onMessage);
    // 清理录制资源
    if (isRecording.value) {
        stopRecording();
    }
});
</script>

<style scoped>
#digital-human-iframe {
    max-width: 100%;
    height: 100%;
    max-height: 100%;
    aspect-ratio: 9/16;
    border: none;
}

.realtime-dh-wrapper {
    width: 100%;
    height: 100%;
    background-color: #fff;
    display: flex;
    justify-content: center;
    align-items: center;

    .realtime-dh-inner {
        width: 100%;
        height: 100%;
        /* max-width: 1200px;
        max-height: 780px; */
        display: flex;
        padding: 12px 24px 24px 24px;
        gap: 24px;
        box-sizing: border-box;
    }

    .realtime-dh-left-wrapper {
        width: 392px;
        height: 100%;
        flex-shrink: 0;
        display: flex;
        flex-direction: column;
    }

    .realtime-dh-right-wrapper {
        flex: 1;
        padding-top: 60px;

        .realtime-dh-right-inner {
            position: relative;
            width: 100%;
            height: 100%;
            border-radius: 12px;
            overflow: hidden;
            background: #dde3f0;
            text-align: center;
            display: flex;
            justify-content: center;
            align-items: center;
        }

        .dh-realtime-right-top-box {
            position: absolute;
            right: 16px;
            top: 16px;
            display: flex;
            gap: 8px;
        }

        .dh-realtime-svg-wrapper {
            display: flex;
            align-items: center;
            justify-content: center;
            width: 36px;
            height: 36px;
            border-radius: 6px;
            border: 1px solid #dde3f0;
            background: #fff;
            cursor: pointer;

            &:hover {
                border: 1px solid #007aff;
            }

            .setting-icon,
            .mute-icon {
                width: 16px;
                height: 16px;
            }
        }

        .realtime-dh-right-tip {
            position: absolute;
            left: 50%;
            cursor: pointer;
            top: 25%;
            transform: translateX(-50%);
        }

        /* 录制按钮样式 */
        .record-btn {
            &.recording {
                border: 1px solid #FF4444;
                background: #FFF0F0;
            }

            .record-icon {
                width: 16px;
                height: 16px;
            }

            .record-indicator {
                width: 12px;
                height: 12px;
                background: #FF4444;
                border-radius: 2px;
                animation: pulse 1s ease-in-out infinite;
            }
        }

        /* 录制时间显示 */
        .recording-time {
            position: absolute;
            left: 16px;
            top: 16px;
            display: flex;
            align-items: center;
            gap: 8px;
            padding: 6px 12px;
            background: rgba(255, 68, 68, 0.9);
            color: #fff;
            border-radius: 6px;
            font-size: 14px;
            font-weight: 500;

            .recording-dot {
                width: 8px;
                height: 8px;
                background: #fff;
                border-radius: 50%;
                animation: blink 1s ease-in-out infinite;
            }
        }

        @keyframes pulse {
            0%, 100% {
                opacity: 1;
            }
            50% {
                opacity: 0.5;
            }
        }

        @keyframes blink {
            0%, 100% {
                opacity: 1;
            }
            50% {
                opacity: 0.3;
            }
        }
    }
}
</style>