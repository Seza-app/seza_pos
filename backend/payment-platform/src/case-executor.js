'use strict';
class CaseExecutor {
  async execute() { throw new Error('An authorized provider executor is required.'); }
}
class TestCaseExecutor extends CaseExecutor {
  constructor({ fail = false } = {}) { super(); this.fail = fail; }
  async execute({ caseId }) { if (this.fail) throw new Error('test_executor_failure'); return { reference: `test-${caseId}` }; }
}
module.exports = { CaseExecutor, TestCaseExecutor };
