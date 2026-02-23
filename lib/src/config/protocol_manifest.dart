const Set<String> knownAppServerNotificationMethods = {
  'error',
  'thread/started',
  'thread/name/updated',
  'thread/tokenUsage/updated',
  'turn/started',
  'turn/completed',
  'turn/diff/updated',
  'turn/plan/updated',
  'item/started',
  'item/completed',
  'rawResponseItem/completed',
  'item/agentMessage/delta',
  'item/plan/delta',
  'item/commandExecution/outputDelta',
  'item/commandExecution/terminalInteraction',
  'item/fileChange/outputDelta',
  'item/mcpToolCall/progress',
  'mcpServer/oauthLogin/completed',
  'account/updated',
  'account/rateLimits/updated',
  'app/list/updated',
  'item/reasoning/summaryTextDelta',
  'item/reasoning/summaryPartAdded',
  'item/reasoning/textDelta',
  'thread/compacted',
  'deprecationNotice',
  'configWarning',
  'windows/worldWritableWarning',
  'account/login/completed',
  'authStatusChange',
  'loginChatGptComplete',
  'sessionConfigured',
  'thread/list.updated',
  'thread.updated',
};

const Set<String> knownAppServerRequestMethods = {
  'item/commandExecution/requestApproval',
  'item/fileChange/requestApproval',
  'item/tool/requestUserInput',
  'item/tool/call',
  'account/chatgptAuthTokens/refresh',
  'applyPatchApproval',
  'execCommandApproval',
};

bool isKnownAppServerMethod(String method) {
  if (method.startsWith('codex/event/')) {
    return true;
  }
  return knownAppServerNotificationMethods.contains(method) ||
      knownAppServerRequestMethods.contains(method);
}
