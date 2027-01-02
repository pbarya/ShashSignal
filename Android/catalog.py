import pathlib,json,urllib.parse
p=pathlib.Path
rows=json.loads(p('../Shared/stations.json').read_text())+json.loads(p('../Shared/television.json').read_text())
picks=p('../Shared/Quick picks.m3u').read_text().splitlines()
for x in rows:
 x['quick']=x['url'] in picks
 assert urllib.parse.urlsplit(x['url']).scheme in ('http','https')
assert len(set(x['url'] for x in rows))==552 and sum(x['quick'] for x in rows)==27
rows.sort(key=lambda x:0 if x['name']=='FM Rainbow Lucknow' else 1)
p('assets/stations.json').write_text(json.dumps(rows,ensure_ascii=False))
