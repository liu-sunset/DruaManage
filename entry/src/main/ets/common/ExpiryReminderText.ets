export interface ExpiryReminderText {
  title: string;
  content: string;
}

export function buildExpiryReminderText(name: string, remainingDays: number): ExpiryReminderText {
  const trimmedName = name.trim();
  const medicineName = trimmedName.length > 0 ? trimmedName : '药品';
  if (remainingDays <= 0) {
    return {
      title: medicineName + ' 今天到期',
      content: medicineName + ' 今天到期，请检查是否已购新药'
    };
  }
  return {
    title: medicineName + ' 即将过期',
    content: medicineName + ' 还有 ' + remainingDays.toString() + ' 天到期，请及时购买新药'
  };
}
