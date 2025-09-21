import { describe, it, expect, beforeEach } from "vitest";
import { uintCV } from "@stacks/transactions";

const ERR_NOT_AUTHORIZED = 100;
const ERR_INVALID_PROJECT_ID = 101;
const ERR_INVALID_MEMBER = 102;
const ERR_INVALID_PERCENTAGE = 103;
const ERR_PERCENTAGES_NOT_SUM_100 = 104;
const ERR_NO_REVENUE = 105;
const ERR_ALREADY_CLAIMED = 106;
const ERR_PROJECT_NOT_FOUND = 107;
const ERR_INVALID_AMOUNT = 108;
const ERR_INVALID_THRESHOLD = 109;
const ERR_INVALID_VESTING_PERIOD = 115;
const ERR_INVALID_LOCK_PERIOD = 116;
const ERR_INVALID_MIN_AMOUNT = 117;
const ERR_INVALID_MAX_AMOUNT = 118;
const ERR_INVALID_CURRENCY = 119;
const ERR_INVALID_TIMESTAMP = 121;
const ERR_INVALID_UPDATE = 112;

interface Project {
  name: string;
  creator: string;
  totalRevenue: number;
  unclaimedRevenue: number;
  timestamp: number;
  status: boolean;
  minAmount: number;
  maxAmount: number;
  currency: string;
  vestingPeriod: number;
  lockPeriod: number;
  threshold: number;
}

interface MemberShare {
  percentage: number;
  claimed: number;
  vested: number;
  lockedUntil: number;
}

interface Result<T> {
  ok: boolean;
  value: T;
}

class SplitDistributorMock {
  state: {
    nextProjectId: number;
    maxProjects: number;
    distributionFee: number;
    adminPrincipal: string;
    projects: Map<number, Project>;
    projectMembers: Map<string, MemberShare>;
  } = {
    nextProjectId: 0,
    maxProjects: 1000,
    distributionFee: 500,
    adminPrincipal: "ST1TEST",
    projects: new Map(),
    projectMembers: new Map(),
  };
  blockHeight: number = 0;
  caller: string = "ST1TEST";
  stxTransfers: Array<{ amount: number; from: string; to: string }> = [];

  constructor() {
    this.reset();
  }

  reset() {
    this.state = {
      nextProjectId: 0,
      maxProjects: 1000,
      distributionFee: 500,
      adminPrincipal: "ST1TEST",
      projects: new Map(),
      projectMembers: new Map(),
    };
    this.blockHeight = 0;
    this.caller = "ST1TEST";
    this.stxTransfers = [];
  }

  setAdmin(newAdmin: string): Result<boolean> {
    if (this.caller !== this.state.adminPrincipal) return { ok: false, value: ERR_NOT_AUTHORIZED };
    this.state.adminPrincipal = newAdmin;
    return { ok: true, value: true };
  }

  setDistributionFee(newFee: number): Result<boolean> {
    if (this.caller !== this.state.adminPrincipal) return { ok: false, value: ERR_NOT_AUTHORIZED };
    this.state.distributionFee = newFee;
    return { ok: true, value: true };
  }

  createProject(
    name: string,
    minAmount: number,
    maxAmount: number,
    currency: string,
    vestingPeriod: number,
    lockPeriod: number,
    threshold: number
  ): Result<number> {
    if (this.state.nextProjectId >= this.state.maxProjects) return { ok: false, value: ERR_INVALID_PROJECT_ID };
    if (!name || name.length > 100) return { ok: false, value: ERR_INVALID_UPDATE };
    if (minAmount <= 0) return { ok: false, value: ERR_INVALID_MIN_AMOUNT };
    if (maxAmount <= 0) return { ok: false, value: ERR_INVALID_MAX_AMOUNT };
    if (!["STX", "BTC", "USD"].includes(currency)) return { ok: false, value: ERR_INVALID_CURRENCY };
    if (vestingPeriod > 365) return { ok: false, value: ERR_INVALID_VESTING_PERIOD };
    if (lockPeriod > 90) return { ok: false, value: ERR_INVALID_LOCK_PERIOD };
    if (threshold <= 0 || threshold > 100) return { ok: false, value: ERR_INVALID_THRESHOLD };

    const id = this.state.nextProjectId;
    const project: Project = {
      name,
      creator: this.caller,
      totalRevenue: 0,
      unclaimedRevenue: 0,
      timestamp: this.blockHeight,
      status: true,
      minAmount,
      maxAmount,
      currency,
      vestingPeriod,
      lockPeriod,
      threshold,
    };
    this.state.projects.set(id, project);
    this.state.nextProjectId++;
    return { ok: true, value: id };
  }

  addMember(projectId: number, member: string, percentage: number): Result<boolean> {
    const project = this.state.projects.get(projectId);
    if (!project) return { ok: false, value: ERR_PROJECT_NOT_FOUND };
    if (this.caller !== project.creator) return { ok: false, value: ERR_NOT_AUTHORIZED };
    if (percentage <= 0 || percentage > 10000) return { ok: false, value: ERR_INVALID_PERCENTAGE };
    const key = `${projectId}-${member}`;
    this.state.projectMembers.set(key, {
      percentage,
      claimed: 0,
      vested: 0,
      lockedUntil: this.blockHeight + project.lockPeriod,
    });
    return { ok: true, value: true };
  }

  depositRevenue(projectId: number, amount: number): Result<boolean> {
    const project = this.state.projects.get(projectId);
    if (!project) return { ok: false, value: ERR_PROJECT_NOT_FOUND };
    if (!project.status) return { ok: false, value: ERR_INVALID_AMOUNT };
    if (amount <= 0) return { ok: false, value: ERR_INVALID_AMOUNT };
    this.stxTransfers.push({ amount, from: this.caller, to: "contract" });
    project.totalRevenue += amount;
    project.unclaimedRevenue += amount;
    return { ok: true, value: true };
  }

  claimShare(projectId: number): Result<number> {
    const project = this.state.projects.get(projectId);
    if (!project) return { ok: false, value: ERR_PROJECT_NOT_FOUND };
    const key = `${projectId}-${this.caller}`;
    const share = this.state.projectMembers.get(key);
    if (!share) return { ok: false, value: ERR_INVALID_MEMBER };
    if (this.blockHeight < share.lockedUntil) return { ok: false, value: ERR_INVALID_TIMESTAMP };
    if (share.vested <= 0) return { ok: false, value: ERR_ALREADY_CLAIMED };
    const amount = share.vested;
    this.stxTransfers.push({ amount, from: "contract", to: this.caller });
    share.vested = 0;
    share.claimed += amount;
    return { ok: true, value: amount };
  }

  getProjectCount(): Result<number> {
    return { ok: true, value: this.state.nextProjectId };
  }
}

describe("SplitDistributor", () => {
  let contract: SplitDistributorMock;

  beforeEach(() => {
    contract = new SplitDistributorMock();
    contract.reset();
  });

  it("creates a project successfully", () => {
    const result = contract.createProject("ProjectA", 100, 1000, "STX", 30, 7, 50);
    expect(result.ok).toBe(true);
    expect(result.value).toBe(0);
  });

  it("rejects invalid vesting period", () => {
    const result = contract.createProject("InvalidVesting", 100, 1000, "STX", 400, 7, 50);
    expect(result.ok).toBe(false);
    expect(result.value).toBe(ERR_INVALID_VESTING_PERIOD);
  });

  it("adds member successfully", () => {
    contract.createProject("ProjectB", 100, 1000, "STX", 30, 7, 50);
    const result = contract.addMember(0, "ST2MEMBER", 2500);
    expect(result.ok).toBe(true);
  });

  it("rejects invalid percentage", () => {
    contract.createProject("ProjectC", 100, 1000, "STX", 30, 7, 50);
    const result = contract.addMember(0, "ST2MEMBER", 10001);
    expect(result.ok).toBe(false);
    expect(result.value).toBe(ERR_INVALID_PERCENTAGE);
  });

  it("deposits revenue successfully", () => {
    contract.createProject("ProjectD", 100, 1000, "STX", 30, 7, 50);
    const result = contract.depositRevenue(0, 5000);
    expect(result.ok).toBe(true);
    expect(contract.stxTransfers).toEqual([{ amount: 5000, from: "ST1TEST", to: "contract" }]);
  });

  it("claims share successfully", () => {
    contract.createProject("ProjectE", 100, 1000, "STX", 30, 7, 50);
    contract.addMember(0, "ST1TEST", 10000);
    contract.depositRevenue(0, 10000);
    const shareKey = `0-ST1TEST`;
    const share = contract.state.projectMembers.get(shareKey);
    if (share) share.vested = 10000;
    contract.blockHeight = 10;
    const result = contract.claimShare(0);
    expect(result.ok).toBe(true);
    expect(result.value).toBe(10000);
  });

  it("rejects claim before lock period", () => {
    contract.createProject("ProjectF", 100, 1000, "STX", 30, 7, 50);
    contract.addMember(0, "ST1TEST", 10000);
    contract.depositRevenue(0, 10000);
    const shareKey = `0-ST1TEST`;
    const share = contract.state.projectMembers.get(shareKey);
    if (share) share.vested = 10000;
    contract.blockHeight = 5;
    const result = contract.claimShare(0);
    expect(result.ok).toBe(false);
    expect(result.value).toBe(ERR_INVALID_TIMESTAMP);
  });

  it("sets distribution fee successfully", () => {
    const result = contract.setDistributionFee(1000);
    expect(result.ok).toBe(true);
    expect(contract.state.distributionFee).toBe(1000);
  });

  it("rejects fee change by non-admin", () => {
    contract.caller = "ST3FAKE";
    const result = contract.setDistributionFee(1000);
    expect(result.ok).toBe(false);
    expect(result.value).toBe(ERR_NOT_AUTHORIZED);
  });

  it("returns correct project count", () => {
    contract.createProject("ProjectG", 100, 1000, "STX", 30, 7, 50);
    contract.createProject("ProjectH", 200, 2000, "BTC", 60, 14, 60);
    const result = contract.getProjectCount();
    expect(result.ok).toBe(true);
    expect(result.value).toBe(2);
  });

  it("parses project parameters with Clarity types", () => {
    const minAmount = uintCV(100);
    const maxAmount = uintCV(1000);
    expect(minAmount.value).toEqual(BigInt(100));
    expect(maxAmount.value).toEqual(BigInt(1000));
  });
});