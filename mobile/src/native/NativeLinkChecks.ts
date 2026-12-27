import type { TurboModule } from 'react-native';
import { TurboModuleRegistry } from 'react-native';

export type Check = {
  id: string;
  createdAt: number;
  reason: string;
  version: string;
  source?: string;
};

export type AssistantState = {
  state: string;
  percent: number;
  version: string;
};
export type Account = {
  provider: string;
  email: string;
  online: boolean;
};
export interface Spec extends TurboModule {
  account(action: string): Promise<Account>;
  reviewStatus(): Promise<string>;
  requestReview(reason: string): Promise<string>;
  cancelReview(): Promise<void>;
  assistantStatus(): Promise<AssistantState>;
  installAssistant(): Promise<void>;
  cancelInstall(): Promise<void>;
  removeAssistant(): Promise<void>;
  assist(reason: string, locale: string): Promise<string>;
  stopAssistant(): Promise<void>;
  syncInbox(): Promise<string>;
  listenerConnected(): Promise<boolean>;
  requestAlerts(): Promise<boolean>;
  history(): Promise<Array<Check>>;
  verify(link: string): Promise<Check>;
  verifyText(message: string): Promise<Check>;
  pickAudio(): Promise<Check>;
  language(): Promise<string>;
  setLanguage(locale: string): Promise<void>;
  notificationAccess(): Promise<boolean>;
}

export default TurboModuleRegistry.getEnforcing<Spec>('NativeLinkChecks');
