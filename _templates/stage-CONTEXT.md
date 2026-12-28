# {NN}_{stage-name} - {the job in five words}

One job: {the single thing this stage does}.

## Inputs
- Working (this run): `../{prev-stage-folder}/output/{file}`
- Reference (every run): `../../_shared/{rules-file}.md`

Do NOT load: other stages' references, unrelated `_shared/` files, or full `app/` source unless named above.

## Process
1. If an input is missing or empty, stop and say which.
2. {Transform inputs into outputs following the reference constraints.}
3. {Keep output concise and directly actionable.}

## Outputs
- `{artifact}.md` -> `output/`

## Check
{One concrete verification act by a person, script, or command. Non-human checks write `check.md` beside the output starting with `pass` or `fail: <why>`.}
