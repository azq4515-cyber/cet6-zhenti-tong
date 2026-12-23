import { textToSpeech } from '@kit.CoreSpeechKit';

/**
 * 单词发音服务：使用 Core Speech Kit 的离线英文 TTS（en-US，女声 8）。
 */
class SpeechServiceImpl {
  private engine: textToSpeech.TextToSpeechEngine | null = null;
  private creating: boolean = false;
  private pending: Map<string, (ok: boolean) => void> = new Map();
  private seq: number = 0;

  private async getEngine(): Promise<textToSpeech.TextToSpeechEngine> {
    if (this.engine !== null) {
      return this.engine;
    }
    const listener: textToSpeech.SpeakListener = {
      onStart: (requestId: string, response: textToSpeech.StartResponse): void => {
      },
      onComplete: (requestId: string, response: textToSpeech.CompleteResponse): void => {
        this.finish(requestId, true);
      },
      onStop: (requestId: string, response: textToSpeech.StopResponse): void => {
        this.finish(requestId, true);
      },
      onError: (requestId: string, errorCode: number, errorMessage: string): void => {
        this.finish(requestId, false);
      }
    };
    this.creating = true;
    try {
      const params: textToSpeech.CreateEngineParams = {
        language: 'en-US',
        person: 8,
        online: 1
      };
      const eng: textToSpeech.TextToSpeechEngine = await textToSpeech.createEngine(params);
      eng.setListener(listener);
      this.engine = eng;
      return eng;
    } finally {
      this.creating = false;
    }
  }

  private finish(requestId: string, ok: boolean): void {
    const cb: ((ok: boolean) => void) | undefined = this.pending.get(requestId);
    if (cb !== undefined) {
      this.pending.delete(requestId);
      cb(ok);
    }
  }

  /** 朗读英文单词，返回是否成功播报 */
  async speak(text: string): Promise<boolean> {
    if (text.trim().length === 0) {
      return false;
    }
    try {
      const eng: textToSpeech.TextToSpeechEngine = await this.getEngine();
      this.seq++;
      const requestId: string = `cet6word${this.seq}`;
      const extra: Record<string, Object> = {
        'queueMode': 0,
        'speed': 1,
        'volume': 2,
        'pitch': 1,
        'languageContext': 0,
        'audioType': 'pcm',
        'soundChannel': 3,
        'playType': 1
      };
      const speakParams: textToSpeech.SpeakParams = {
        requestId: requestId,
        extraParams: extra
      };
      return await new Promise<boolean>((resolve: (ok: boolean) => void) => {
        this.pending.set(requestId, resolve);
        try {
          eng.speak(text, speakParams);
        } catch (e) {
          this.pending.delete(requestId);
          resolve(false);
        }
      });
    } catch (e) {
      return false;
    }
  }
}

export const SpeechService: SpeechServiceImpl = new SpeechServiceImpl();