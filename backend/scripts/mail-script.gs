function doPost(e) {
  const reply = (data) => ContentService.createTextOutput(JSON.stringify(data)).setMimeType(ContentService.MimeType.JSON);
  try {
    const req = JSON.parse(e.postData.contents);
    const secret = PropertiesService.getScriptProperties().getProperty('MAIL_SECRET');
    if (!secret || req.secret !== secret) return reply({ ok: false, error: 'unauthorised' });
    if (!req.to || !req.subject || !req.text) return reply({ ok: false, error: 'missing fields' });
    if (MailApp.getRemainingDailyQuota() < 1) return reply({ ok: false, error: 'daily limit reached' });
    MailApp.sendEmail({ to: req.to, subject: req.subject, body: req.text, name: req.name || 'EcoSnap' });
    return reply({ ok: true, remaining: MailApp.getRemainingDailyQuota() });
  } catch (err) {
    return reply({ ok: false, error: String(err) });
  }
}
