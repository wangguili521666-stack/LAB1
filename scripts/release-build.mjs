import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
const root=fileURLToPath(new URL('../',import.meta.url)); process.chdir(root);
const exec=(cmd,args,extra={})=>execFileSync(cmd,args,{stdio:'inherit',...extra});
const revision=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim();
if(execFileSync('git',['status','--porcelain'],{encoding:'utf8'}).trim()) throw Error('发布必须来自干净的已提交版本');
const run=process.env.GITHUB_RUN_ID || 'local';
const attempt=process.env.GITHUB_RUN_ATTEMPT || '1';
const release=`${revision}-${run}-${attempt}`;
if(!/^[a-f0-9]{40}-[a-z0-9]+-\d+$/.test(release))throw Error('非法发布版本');
const stage=fs.mkdtempSync(path.join(os.tmpdir(),'lab1-release-'));
try{
 let fingerprints=[];
 for(const module of ['D1','D2','D3','M1','M2','M3']) for(const file of fs.readdirSync(`backend/${module}/migrations`).filter(f=>f.endsWith('.sql')).sort()) fingerprints.push(module+'/'+file+'\n'+fs.readFileSync(`backend/${module}/migrations/${file}`,'utf8').replace(/\r\n/g,'\n'));
 const meta={release,revision,run,attempt,createdAt:new Date().toISOString(),schema:createHash('sha256').update(fingerprints.join('\n')).digest('hex')};
 // Include only committed build inputs. Ignored local credentials never enter the release.
 const files=execFileSync('git',['ls-files','-z','--','backend','frontend','deploy','db/init','.dockerignore','.env.example'],{encoding:'utf8'}).split('\0').filter(Boolean);
 for(const file of files){
  if(path.basename(file)==='.DS_Store')continue;
  if(!fs.lstatSync(file).isFile())throw Error(`Expected regular build input: ${file}`);
  const dest=path.join(stage,file);
  fs.mkdirSync(path.dirname(dest),{recursive:true});
  fs.copyFileSync(file,dest);
  // MySQL sources non-executable init scripts as its unprivileged container user.
  if(file.startsWith('db/init/'))fs.chmodSync(dest,0o644);
 }
 const metadata=JSON.stringify(meta,null,2)+'\n';
 fs.writeFileSync(path.join(stage,'deploy/release.json'),metadata);
 fs.writeFileSync(path.join(stage,'release.json'),metadata);
 const c=JSON.parse(execFileSync('docker',['compose','--env-file','.env.example','config','--no-interpolate','--no-env-resolution','--format','json'],{encoding:'utf8'}));
 delete c.name; c.networks={default:{}}; c.volumes={mysql_data:{}};
 for(const [service,v] of Object.entries(c.services)){
  delete v.build; delete v.ports; delete v.extra_hosts;
  v.logging={driver:'json-file',options:{'max-size':'10m','max-file':'3'}};
  if(service!=='mysql'){v.image=`lab1-${service}:${release}`;
   v.build=service==='frontend'?{context:'.',dockerfile:'deploy/Dockerfile.frontend'}:{context:`./backend/${service.toUpperCase()}`};
   v.build.labels={'org.opencontainers.image.revision':revision};
   v.environment={...v.environment,NODE_OPTIONS:'--max-old-space-size=96'};delete v.volumes;}
 }
 for(const [service,port] of Object.entries({d1:3004,d2:3005,d3:3006,m1:3001,m2:3002,m3:3003})){
  c.services[service].command=['sh','-c','npm run migrate && exec node src/index.js'];
  c.services[service].healthcheck={test:['CMD','wget','-q','-O','/dev/null',`http://127.0.0.1:${port}/api/${service}/health`],interval:'30s',timeout:'10s',retries:10,start_period:'90s'};
 }
 const front=c.services.frontend; front.environment={};front.ports=['${LAB1_BIND:-0.0.0.0}:${LAB1_PORT:-80}:80'];
 front.depends_on=Object.fromEntries(['d1','d2','d3','m1','m2','m3'].map(s=>[s,{condition:'service_healthy'}]));
 front.healthcheck={test:['CMD','wget','-q','-O','/dev/null','http://127.0.0.1/healthz'],interval:'10s',timeout:'5s',retries:6};
 const db=c.services.mysql;db.env_file=[{path:'./.env',required:true}];db.volumes=[{type:'volume',source:'mysql_data',target:'/var/lib/mysql'},{type:'bind',source:'./db/init',target:'/docker-entrypoint-initdb.d',read_only:true}];
 db.command.push('--innodb-buffer-pool-size=64M','--performance-schema=OFF','--max-connections=100','--innodb-log-buffer-size=8M');
 fs.writeFileSync(path.join(stage,'compose.json'),JSON.stringify(c,null,2));
 fs.copyFileSync('scripts/server-release.sh',path.join(stage,'server-release.sh'));
 fs.mkdirSync('artifacts',{recursive:true});const archive=path.join(root,'artifacts',`source-${release}.tar.gz`);
 exec('tar',['-czf',archive,'-C',stage,'.']);
 fs.writeFileSync(archive+'.sha256',createHash('sha256').update(fs.readFileSync(archive)).digest('hex')+'  '+path.basename(archive)+'\n');
 console.log(`RELEASE=${release}\nBUNDLE=${archive}`);
 if(process.env.GITHUB_OUTPUT)fs.appendFileSync(process.env.GITHUB_OUTPUT,`release=${release}\n`);
}finally{fs.rmSync(stage,{recursive:true,force:true});}
