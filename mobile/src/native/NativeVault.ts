import type { TurboModule } from 'react-native';
import { TurboModuleRegistry } from 'react-native';

export type OpenVault = { token: string; payload: string };
export type DeviceReview = { secured: boolean; notifications: boolean };
export interface Spec extends TurboModule {
  unlock(reason: string): Promise<OpenVault>;
  save(token: string, payload: string): Promise<void>;
  lock(): Promise<void>;
  review(): Promise<DeviceReview>;
  pickText(): Promise<string>;
}
export default TurboModuleRegistry.getEnforcing<Spec>('NativeVault');
