/** 城市条目 */
export interface CityData {
  name: string;
  pinyin: string;
}

/** 按首字母分组的城市数据 */
export interface CityGroup {
  letter: string;
  cities: CityData[];
}