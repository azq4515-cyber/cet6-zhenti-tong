import { media } from '@kit.MediaKit';
import { resourceManager } from '@kit.LocalizationKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { promptAction } from '@kit.ArkUI';
import { AppColors, ExamConstants, StorageKeys } from '../common/Constants';

/** 供页面持有、在离开详情页时停止并释放播放器 */
export class AudioPlayerController {
  private stopFn: (() => void) | null = null;

  setStop(fn: (() => void) | null): void {
    this.stopFn = fn;
  }

  stopAndRelease(): void {
    if (this.stopFn !== null) {
      this.stopFn();
    }
  }
}

/**
 * 听力音频播放器：支持 AVPlayer 在线地址与 rawfile 本地音频、播放/暂停、进度条拖动与时间显示；
 * 增强功能：0.75x/1.0x/1.25x/1.5x 倍速、±10 秒快退快进、30 秒片段循环、记住上次播放位置。
 */
@Component
export struct AudioPlayer {
  @Prop audioUrl: string = '';
  controller: AudioPlayerController = new AudioPlayerController();
  @State isPlaying: boolean = false;
  @State isPrepared: boolean = false;
  @State isCompleted: boolean = false;
  @State playPos: number = 0;
  @State duration: number = 0;
  @State errorMsg: string = '';
  @State speed: number = 1.0;
  @State loopOn: boolean = false;
  @State loopStart: number = 0;
  @State loopEnd: number = 0;
  private avPlayer: media.AVPlayer | null = null;
  private dragging: boolean = false;
  private rawFdPath: string = '';
  private restoreChecked: boolean = false;
  private lastSavedSec: number = -1;
  private lastLoopSeekAt: number = 0;
  private speedOptions: number[] = [0.75, 1.0, 1.25, 1.5];
  private speedEnums: media.PlaybackSpeed[] = [
    media.PlaybackSpeed.SPEED_FORWARD_0_75_X,
    media.PlaybackSpeed.SPEED_FORWARD_1_00_X,
    media.PlaybackSpeed.SPEED_FORWARD_1_25_X,
    media.PlaybackSpeed.SPEED_FORWARD_1_50_X
  ];

  aboutToAppear(): void {
    this.controller.setStop(() => {
      this.releasePlayer();
    });
    this.initPlayer();
  }

  aboutToDisappear(): void {
    this.controller.setStop(null);
    this.releasePlayer();
  }

  // ==================== 播放位置记忆 ====================

  private posKey(): string {
    return 'audio_pos_' + this.audioUrl.replace(/[^A-Za-z0-9]/g, '_');
  }

  private loadSavedPos(): number {
    if (this.audioUrl.length === 0) {
      return 0;
    }
    try {
      const store: preferences.Preferences =
        preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
      const value: number = store.getSync(this.posKey(), 0) as number;
      return value > 0 ? value : 0;
    } catch (e) {
      return 0;
    }
  }

  private savePos(ms: number): void {
    if (this.audioUrl.length === 0) {
      return;
    }
    try {
      const store: preferences.Preferences =
        preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
      store.putSync(this.posKey(), Math.max(0, Math.floor(ms)));
      store.flush();
    } catch (e) {
      // 忽略持久化异常
    }
  }

  private saveCurrentPos(): void {
    if (!this.isPrepared || this.duration <= 0 || this.audioUrl.length === 0) {
      return;
    }
    let pos: number = this.playPos;
    if (pos >= this.duration - 2000) {
      pos = 0;
    }
    this.savePos(pos);
    this.lastSavedSec = Math.floor(pos / 1000);
  }

  // ==================== 播放器生命周期 ====================

  private releasePlayer(): void {
    if (this.avPlayer !== null) {
      this.saveCurrentPos();
      const player: media.AVPlayer = this.avPlayer;
      this.avPlayer = null;
      try {
        player.release();
      } catch (e) {
        // 忽略释放异常
      }
    }
    if (this.rawFdPath.length > 0) {
      try {
        getContext().resourceManager.closeRawFd(this.rawFdPath);
      } catch (e) {
        // 忽略关闭异常
      }
      this.rawFdPath = '';
    }
  }

  private async initPlayer(): Promise<void> {
    if (this.audioUrl.length === 0) {
      this.errorMsg = '音频暂缺';
      return;
    }
    try {
      const player: media.AVPlayer = await media.createAVPlayer();
      this.avPlayer = player;
      player.on('error', (err: BusinessError) => {
        this.errorMsg = '音频加载失败';
        this.isPlaying = false;
      });
      player.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          player.prepare().catch(() => {
            this.errorMsg = '音频加载失败';
          });
        } else if (state === 'prepared') {
          this.isPrepared = true;
          this.duration = player.duration;
          this.applySpeed();
          if (!this.restoreChecked) {
            this.restoreChecked = true;
            const saved: number = this.loadSavedPos();
            if (saved > 1000 && this.duration > 0 && saved < this.duration - 2000) {
              this.playPos = saved;
              this.lastSavedSec = Math.floor(saved / 1000);
              try {
                player.seek(saved, media.SeekMode.SEEK_CLOSEST);
              } catch (e) {
                // 忽略恢复位置异常
              }
            }
          }
        } else if (state === 'playing') {
          this.isPlaying = true;
        } else if (state === 'paused') {
          this.isPlaying = false;
          this.saveCurrentPos();
        } else if (state === 'completed') {
          this.isPlaying = false;
          this.isCompleted = true;
          this.playPos = 0;
          this.savePos(0);
          this.lastSavedSec = -1;
        }
      });
      player.on('timeUpdate', (time: number) => {
        if (!this.dragging) {
          this.playPos = time;
        }
        // 片段循环：到达循环终点时跳回起点
        if (this.loopOn && this.loopEnd > this.loopStart && time >= this.loopEnd - 60) {
          const now: number = Date.now();
          if (now - this.lastLoopSeekAt > 800) {
            this.lastLoopSeekAt = now;
            this.isCompleted = false;
            try {
              player.seek(this.loopStart, media.SeekMode.SEEK_CLOSEST);
            } catch (e) {
              // 忽略循环跳转异常
            }
            this.playPos = this.loopStart;
          }
          return;
        }
        // 每 5 秒记住一次播放位置
        const sec: number = Math.floor(time / 1000);
        if (sec > 0 && sec % 5 === 0 && sec !== this.lastSavedSec && this.duration > 0 &&
          time < this.duration - 2000) {
          this.lastSavedSec = sec;
          this.savePos(time);
        }
      });
      if (this.audioUrl.startsWith('rawfile:')) {
        const path: string = this.audioUrl.substring('rawfile:'.length);
        const fd: resourceManager.RawFileDescriptor = await getContext().resourceManager.getRawFd(path);
        this.rawFdPath = path;
        player.fdSrc = fd;
      } else {
        player.url = this.audioUrl;
      }
    } catch (e) {
      this.errorMsg = '音频加载失败';
    }
  }

  private formatTime(ms: number): string {
    const total: number = Math.max(0, Math.floor(ms / 1000));
    const min: number = Math.floor(total / 60);
    const sec: number = total % 60;
    const mm: string = min < 10 ? '0' + min.toString() : min.toString();
    const ss: string = sec < 10 ? '0' + sec.toString() : sec.toString();
    return `${mm}:${ss}`;
  }

  private togglePlay(): void {
    const player: media.AVPlayer | null = this.avPlayer;
    if (player === null || !this.isPrepared) {
      return;
    }
    if (this.isPlaying) {
      player.pause().catch(() => {
        promptAction.showToast({ message: '音频播放失败', duration: 1500 });
      });
    } else if (this.isCompleted) {
      this.isCompleted = false;
      this.playPos = 0;
      player.play().catch(() => {
        this.errorMsg = '音频加载失败';
      });
    } else {
      player.play().catch(() => {
        this.errorMsg = '音频加载失败';
      });
    }
  }

  private seekTo(ms: number): void {
    const player: media.AVPlayer | null = this.avPlayer;
    if (player === null || !this.isPrepared) {
      return;
    }
    let target: number = ms;
    if (target < 0) {
      target = 0;
    }
    if (this.duration > 0 && target > this.duration) {
      target = this.duration;
    }
    this.isCompleted = false;
    this.playPos = target;
    this.lastLoopSeekAt = 0;
    try {
      player.seek(target, media.SeekMode.SEEK_CLOSEST);
    } catch (e) {
      // 忽略拖动异常
    }
  }

  /** 快退/快进指定毫秒数 */
  private seekRelative(delta: number): void {
    if (!this.isPrepared) {
      return;
    }
    this.seekTo(this.playPos + delta);
  }

  /** 应用当前倍速 */
  private applySpeed(): void {
    const player: media.AVPlayer | null = this.avPlayer;
    if (player === null || !this.isPrepared) {
      return;
    }
    let index: number = this.speedOptions.indexOf(this.speed);
    if (index < 0) {
      index = 1;
    }
    try {
      player.setSpeed(this.speedEnums[index]);
    } catch (e) {
      promptAction.showToast({ message: '当前音频暂不支持该倍速', duration: 1500 });
    }
  }

  /** 在 0.75x / 1.0x / 1.25x / 1.5x 之间循环切换 */
  private cycleSpeed(): void {
    let index: number = this.speedOptions.indexOf(this.speed);
    index = (index + 1) % this.speedOptions.length;
    this.speed = this.speedOptions[index];
    this.applySpeed();
    promptAction.showToast({ message: `播放速度 ${this.speed}x`, duration: 1200 });
  }

  /** 开启/关闭当前进度起 30 秒的片段循环 */
  private toggleLoop(): void {
    if (!this.isPrepared || this.duration <= 0) {
      promptAction.showToast({ message: '音频加载完成后才能开启循环', duration: 1500 });
      return;
    }
    if (this.loopOn) {
      this.loopOn = false;
      this.loopStart = 0;
      this.loopEnd = 0;
      promptAction.showToast({ message: '已关闭片段循环', duration: 1200 });
      return;
    }
    const maxStart: number = Math.max(0, this.duration - 2000);
    const start: number = Math.max(0, Math.min(this.playPos, maxStart));
    const end: number = Math.min(this.duration, start + ExamConstants.LOOP_DURATION_MS);
    if (end - start < 2000) {
      promptAction.showToast({ message: '剩余时长不足，无法开启循环', duration: 1500 });
      return;
    }
    this.loopStart = start;
    this.loopEnd = end;
    this.loopOn = true;
    this.lastLoopSeekAt = 0;
    promptAction.showToast({
      message: `已开启片段循环：${this.formatTime(start)} - ${this.formatTime(end)}`,
      duration: 1800
    });
  }

  build() {
    Column() {
      if (this.errorMsg.length > 0) {
        Text(this.errorMsg)
          .fontSize(13)
          .fontColor(AppColors.TEXT_GRAY)
          .padding({ top: 6, bottom: 6 })
      } else {
        Row() {
          Text(this.isPlaying ? '⏸' : '▶')
            .fontSize(20)
            .fontColor(AppColors.PRIMARY)
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor('#EAF0FF')
            .borderRadius(18)
            .onClick(() => {
              this.togglePlay();
            })
          Slider({
            value: this.playPos,
            min: 0,
            max: this.duration > 0 ? this.duration : 1,
            step: 1000,
            style: SliderStyle.OutSet
          })
            .layoutWeight(1)
            .selectedColor(AppColors.PRIMARY)
            .trackColor('#D9DEE7')
            .blockColor(AppColors.PRIMARY)
            .onChange((value: number, mode: SliderChangeMode) => {
              if (mode === SliderChangeMode.Begin) {
                this.dragging = true;
              }
              this.playPos = value;
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                this.dragging = false;
                this.seekTo(value);
                // 循环开启时，拖动进度条重新设定循环起点
                if (this.loopOn && this.duration > 0) {
                  const maxStart: number = Math.max(0, this.duration - 2000);
                  const start: number = Math.max(0, Math.min(value, maxStart));
                  this.loopStart = start;
                  this.loopEnd = Math.min(this.duration, start + ExamConstants.LOOP_DURATION_MS);
                }
              }
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Row() {
          Text(this.formatTime(this.playPos))
            .fontSize(12)
            .fontColor(AppColors.TEXT_GRAY)
          Blank()
          Text(this.formatTime(this.duration))
            .fontSize(12)
            .fontColor(AppColors.TEXT_GRAY)
        }
        .width('100%')

        Row({ space: 8 }) {
          Text('« 10s')
            .fontSize(12)
            .fontColor(AppColors.PRIMARY)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(AppColors.TAG_BG)
            .borderRadius(12)
            .onClick(() => {
              this.seekRelative(-10000);
            })
          Text('10s »')
            .fontSize(12)
            .fontColor(AppColors.PRIMARY)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(AppColors.TAG_BG)
            .borderRadius(12)
            .onClick(() => {
              this.seekRelative(10000);
            })
          Text(`${this.speed}x`)
            .fontSize(12)
            .fontColor(this.speed === 1.0 ? AppColors.TEXT_SECOND : AppColors.PRIMARY)
            .fontWeight(FontWeight.Bold)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(this.speed === 1.0 ? '#EDF0F5' : AppColors.TAG_BG)
            .borderRadius(12)
            .onClick(() => {
              this.cycleSpeed();
            })
          Blank()
          Text(this.loopOn ? '🔁 循环中' : '🔁 循环30秒')
            .fontSize(12)
            .fontColor(this.loopOn ? Color.White : AppColors.PRIMARY)
            .backgroundColor(this.loopOn ? AppColors.PRIMARY : AppColors.TAG_BG)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(12)
            .onClick(() => {
              this.toggleLoop();
            })
        }
        .width('100%')
        .margin({ top: 8 })
        .alignItems(VerticalAlign.Center)

        if (this.loopOn && this.loopEnd > this.loopStart) {
          Text(`循环区间 ${this.formatTime(this.loopStart)} - ${this.formatTime(this.loopEnd)}（拖动进度条可改起点）`)
            .fontSize(11)
            .fontColor(AppColors.PRIMARY)
            .width('100%')
            .margin({ top: 6 })
        }
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#F8F9FB')
    .borderRadius(10)
  }
}