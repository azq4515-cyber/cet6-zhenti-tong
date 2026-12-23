import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { bundleManager } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { CityData, CityGroup } from '../model/City';
import { StorageKeys } from '../common/Constants';

interface IpGeoResult {
  city?: string;
  region?: string;
  country_name?: string;
  success?: boolean;
}

const APPROX_LOCATION_PERMISSION: Permissions = 'ohos.permission.APPROXIMATELY_LOCATION';
const PRECISE_LOCATION_PERMISSION: Permissions = 'ohos.permission.LOCATION';

/**
 * 城市与定位服务：定位权限申请、近似定位反地理编码、城市列表与当前城市偏好。
 */
class LocationServiceImpl {
  private citiesCache: CityGroup[] | null = null;
  lastError: string = '';

  private getStore(): preferences.Preferences {
    return preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
  }

  getSavedCity(): string {
    try {
      const city: string = this.getStore().getSync('city_preference', '北京') as string;
      return city.length > 0 ? city : '北京';
    } catch (e) {
      return '北京';
    }
  }

  hasSavedCity(): boolean {
    try {
      const city: string = this.getStore().getSync('city_preference', '') as string;
      return city.length > 0;
    } catch (e) {
      return false;
    }
  }

  saveCity(city: string): void {
    try {
      this.getStore().putSync('city_preference', city);
      this.getStore().flush();
    } catch (e) {
      // 忽略持久化异常
    }
    AppStorage.setOrCreate(StorageKeys.CITY_NAME, city);
  }

  hasPermission(): boolean {
    return this.isGranted();
  }

  loadCities(): CityGroup[] {
    if (this.citiesCache !== null) {
      return this.citiesCache;
    }
    try {
      const bytes: Uint8Array = getContext().resourceManager.getRawFileContentSync('cities.json');
      const text: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
      this.citiesCache = JSON.parse(text) as CityGroup[];
      return this.citiesCache;
    } catch (e) {
      this.citiesCache = [];
      return this.citiesCache;
    }
  }

  private isGranted(): boolean {
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      const tokenId: number = info.appInfo.accessTokenId;
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const approx: abilityAccessCtrl.GrantStatus =
        manager.checkAccessTokenSync(tokenId, APPROX_LOCATION_PERMISSION);
      const precise: abilityAccessCtrl.GrantStatus =
        manager.checkAccessTokenSync(tokenId, PRECISE_LOCATION_PERMISSION);
      return approx === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED ||
        precise === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (e) {
      return false;
    }
  }

  /** 确保已获得近似/精确位置权限；未授权时发起系统弹窗申请 */
  async ensurePermission(): Promise<boolean> {
    if (this.isGranted()) {
      return true;
    }
    try {
      const context: common.UIAbilityContext = getContext() as common.UIAbilityContext;
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const result = await atManager.requestPermissionsFromUser(context,
        [APPROX_LOCATION_PERMISSION, PRECISE_LOCATION_PERMISSION]);
      for (let i = 0; i < result.authResults.length; i++) {
        if (result.authResults[i] === 0) {
          return true;
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /** 近似定位 + 反地理编码得到城市名；系统定位不可用或失败时返回空字符串 */
  async locateBySystem(): Promise<string> {
    if (!this.isGranted()) {
      this.lastError = '未授予定位权限';
      return '';
    }
    try {
      if (!geoLocationManager.isLocationEnabled()) {
        this.lastError = '系统定位开关未开启';
        return '';
      }
    } catch (e) {
      // 某些模拟器不支持查询定位开关，继续尝试定位
    }
    try {
      let loc: geoLocationManager.Location | undefined = undefined;
      try {
        loc = geoLocationManager.getLastLocation();
      } catch (e) {
        loc = undefined;
      }
      if (loc === undefined) {
        const request: geoLocationManager.CurrentLocationRequest = {
          priority: geoLocationManager.LocationRequestPriority.FIRST_FIX,
          scenario: geoLocationManager.LocationRequestScenario.DAILY_LIFE_SERVICE,
          maxAccuracy: 1000,
          timeoutMs: 4000
        };
        loc = await geoLocationManager.getCurrentLocation(request);
      }
      if (loc === undefined) {
        this.lastError = '未获取到系统定位';
        return '';
      }
      const geoRequest: geoLocationManager.ReverseGeoCodeRequest = {
        latitude: loc.latitude,
        longitude: loc.longitude,
        maxItems: 1,
        locale: 'zh'
      };
      const addresses: geoLocationManager.GeoAddress[] = await geoLocationManager.getAddressesFromLocation(geoRequest);
      if (addresses.length === 0) {
        this.lastError = '系统反地理编码失败';
        return '';
      }
      const addr: geoLocationManager.GeoAddress = addresses[0];
      const locality: string = addr.locality ?? '';
      const admin: string = addr.administrativeArea ?? '';
      let city: string = locality.length > 0 ? locality : admin;
      if (city.endsWith('市')) {
        city = city.substring(0, city.length - 1);
      }
      if (city.length === 0) {
        this.lastError = '系统定位未返回城市名';
        return '';
      }
      return city;
    } catch (e) {
      this.lastError = '系统定位不可用';
      return '';
    }
  }

  private normalizePlace(raw: string): string {
    let s: string = raw.trim().toLowerCase();
    s = s.replace(/\s+/g, '');
    s = s.replace(/(shi|city|sheng)$/g, '');
    if (s.endsWith('市')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  private matchCityInList(raw: string): string {
    const key: string = this.normalizePlace(raw);
    if (key.length === 0) {
      return '';
    }
    const groups: CityGroup[] = this.loadCities();
    for (let i = 0; i < groups.length; i++) {
      const cities: CityData[] = groups[i].cities;
      for (let j = 0; j < cities.length; j++) {
        const city: CityData = cities[j];
        const nameKey: string = this.normalizePlace(city.name);
        const pinyinKey: string = city.pinyin.toLowerCase().replace(/\s+/g, '');
        if (key === nameKey || key === pinyinKey) {
          return city.name;
        }
      }
    }
    return '';
  }

  private matchRegionCapital(raw: string): string {
    const key: string = this.normalizePlace(raw);
    let pinyin: string = '';
    if (key === 'guangdong') {
      pinyin = 'guangzhou';
    } else if (key === 'guangxi') {
      pinyin = 'nanning';
    } else if (key === 'zhejiang') {
      pinyin = 'hangzhou';
    } else if (key === 'jiangsu') {
      pinyin = 'nanjing';
    } else if (key === 'sichuan') {
      pinyin = 'chengdu';
    } else if (key === 'shandong') {
      pinyin = 'jinan';
    } else if (key === 'henan') {
      pinyin = 'zhengzhou';
    } else if (key === 'hubei') {
      pinyin = 'wuhan';
    } else if (key === 'hunan') {
      pinyin = 'changsha';
    } else if (key === 'fujian') {
      pinyin = 'fuzhou';
    } else if (key === 'shanxi') {
      pinyin = 'taiyuan';
    } else if (key === 'shaanxi') {
      pinyin = 'xian';
    } else if (key === 'hebei') {
      pinyin = 'shijiazhuang';
    } else if (key === 'anhui') {
      pinyin = 'hefei';
    } else if (key === 'jiangxi') {
      pinyin = 'nanchang';
    } else if (key === 'liaoning') {
      pinyin = 'shenyang';
    } else if (key === 'jilin') {
      pinyin = 'changchun';
    } else if (key === 'heilongjiang') {
      pinyin = 'haerbin';
    } else if (key === 'yunnan') {
      pinyin = 'kunming';
    } else if (key === 'guizhou') {
      pinyin = 'guiyang';
    } else if (key === 'gansu') {
      pinyin = 'lanzhou';
    } else if (key === 'qinghai') {
      pinyin = 'xining';
    } else if (key === 'hainan') {
      pinyin = 'haikou';
    }
    return pinyin.length > 0 ? this.matchCityInList(pinyin) : '';
  }

  /** 系统无定位服务（常见于模拟器）时，使用网络 IP 定位兜底 */
  private async locateByIp(): Promise<string> {
    const urls: string[] = ['https://ipapi.co/json/', 'https://ipwho.is/', 'https://ipinfo.io/json'];
    for (let i = 0; i < urls.length; i++) {
      const client: http.HttpRequest = http.createHttp();
      try {
        const resp: http.HttpResponse = await client.request(urls[i], {
          method: http.RequestMethod.GET,
          connectTimeout: 4000,
          readTimeout: 4000,
          header: { 'Accept': 'application/json' }
        });
        if (resp.responseCode === 200) {
          const data: IpGeoResult = JSON.parse(String(resp.result)) as IpGeoResult;
          if (data.city !== undefined && data.city.length > 0) {
            const city: string = this.matchCityInList(data.city);
            if (city.length > 0) {
              return city;
            }
          }
          if (data.region !== undefined && data.region.length > 0) {
            const capital: string = this.matchRegionCapital(data.region);
            if (capital.length > 0) {
              return capital;
            }
          }
        }
      } catch (e) {
        // 尝试下一个定位接口
      } finally {
        client.destroy();
      }
    }
    return '';
  }

  /** 优先系统定位，失败后自动使用网络 IP 定位；失败返回空字符串 */
  async locateCity(): Promise<string> {
    this.lastError = '';
    const systemCity: string = await this.locateBySystem();
    const systemError: string = this.lastError;
    if (systemCity.length > 0) {
      return systemCity;
    }
    const ipCity: string = await this.locateByIp();
    if (ipCity.length > 0) {
      this.lastError = '';
      return ipCity;
    }
    this.lastError = systemError.length > 0 ? `${systemError}，网络定位也失败` : '定位失败';
    return '';
  }
}

export const LocationService: LocationServiceImpl = new LocationServiceImpl();