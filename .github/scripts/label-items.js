// Labels from what an issue or a pull request says about itself. Runs from the
// base branch (workflow_run / issues / schedule), never checks out PR code.
const AUTHORSHIP = ['ai-and-human', 'by-human'];
const PREFIXES = {
  '[xpkg-report]': 'xpkg-report',
  '[xpackage]': 'add-xpkg',
  '[update]': 'update-xpkg',
  '[xlings-res]': 'xlings-res',
  '[luban]': 'luban',
  '[question]': 'question',
};

function wanted(item, isPr, files) {
  const title = item.title || '';
  const body = item.body || '';
  const have = new Set((item.labels || []).map((l) => l.name));
  const want = new Set();
  const declared = body.match(/^[ \t]*Authorship:[ \t]*(ai-and-human|by-human)[ \t]*$/im);
  if (declared && !AUTHORSHIP.some((a) => have.has(a))) want.add(declared[1].toLowerCase());
  if (!isPr) {
    const lower = title.toLowerCase();
    for (const [prefix, label] of Object.entries(PREFIXES)) {
      if (lower.startsWith(prefix)) want.add(label);
    }
  } else {
    for (const f of files) {
      if (/^pkgs\/.+\.lua$/.test(f.filename)) {
        if (f.status === 'added') want.add('add-xpkg');
        else if (f.status !== 'removed') want.add('update-xpkg');
      }
      if (/^pkgs\/luban\//.test(f.filename) || /^libs\/luban[^/]*\.lua$/.test(f.filename)) want.add('luban');
    }
    if (/^fix(\(|:|!)/i.test(title)) want.add('bug');
  }
  return [...want].filter((l) => !have.has(l));
}

async function apply(github, owner, repo, item, isPr, files) {
  const add = wanted(item, isPr, files);
  if (!add.length) return false;
  await github.rest.issues.addLabels({owner, repo, issue_number: item.number, labels: add});
  return true;
}

module.exports = async ({github, context, core}) => {
  const {owner, repo} = context.repo;
  if (context.eventName === 'issues') {
    const item = context.payload.issue;
    return apply(github, owner, repo, item, false, []);
  }
  if (context.eventName === 'schedule') {
    for (const pr of await github.paginate(github.rest.pulls.list,
      {owner, repo, state: 'open', per_page: 100})) {
      const files = await github.paginate(github.rest.pulls.listFiles,
        {owner, repo, pull_number: pr.number, per_page: 100});
      if (await apply(github, owner, repo, pr, true, files)) core.info(`labelled #${pr.number}`);
    }
    return;
  }
  // workflow_run: the payload usually names the PR; fall back to the head SHA.
  const run = context.payload.workflow_run;
  let prs = (run.pull_requests || []).map((p) => p.number);
  if (!prs.length && run.head_sha) {
    for (const pr of await github.paginate(github.rest.pulls.list,
      {owner, repo, state: 'open', per_page: 100})) {
      if (pr.head.sha === run.head_sha) prs = [pr.number];
    }
  }
  for (const number of prs) {
    const {data: pr} = await github.rest.pulls.get({owner, repo, pull_number: number});
    const files = await github.paginate(github.rest.pulls.listFiles,
      {owner, repo, pull_number: number, per_page: 100});
    if (await apply(github, owner, repo, pr, true, files)) core.info(`labelled #${number}`);
  }
};
