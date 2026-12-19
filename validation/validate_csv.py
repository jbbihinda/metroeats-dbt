"""Independent CSV reconstruction and SQL query validation, NOT dbt/BigQuery execution.
Usage: python validation/validate_csv.py /path/to/five/csvs /path/to/results
Requires pandas, Python 3 and the standard-library SQLite engine.
"""
from pathlib import Path
import sys, hashlib, json, re, sqlite3
import pandas as pd
import yaml
from decimal import Decimal
src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True,exist_ok=True)
root=Path(__file__).resolve().parents[1]
def load(name):
    paths=sorted(src.glob('fp_'+name+'*.csv'))
    if len(paths)!=1:raise ValueError(f'Expected one file for {name}: {paths}')
    return pd.read_csv(paths[0],dtype=str).apply(lambda s:s.str.strip().replace('',None))
def key(v):return hashlib.sha256(str(v).encode()).hexdigest().upper()
def lower(df,cols):
    for c in cols:df[c]=df[c].str.lower()
def num(df,cols):
    for c in cols:df[c]=pd.to_numeric(df[c])
def rename(df,**cols):return df.rename(columns=cols)
orders=load('orders');customers=load('customers');restaurants=load('restaurants');items=load('menu_items');drivers=load('drivers')
lower(orders,['customer_email','item_category','payment_method','order_status','restaurant_cuisine'])
lower(customers,['email','loyalty_tier']);lower(restaurants,['cuisine']);lower(items,['item_category']);lower(drivers,['vehicle_type','region','status'])
num(orders,['order_id','customer_id','restaurant_id','driver_id','item_id','quantity','unit_price','line_total','tip','discount'])
num(customers,['customer_id']);num(restaurants,['restaurant_id','commission_rate','is_active']);num(items,['item_id','restaurant_id','base_price']);num(drivers,['driver_id'])
orders=rename(orders,customer_zip='customer_zip_code',line_total='recorded_line_total',discount='discount_amount',tip='order_tip')
customers=rename(customers,zip='zip_code');restaurants=rename(restaurants,zip='zip_code');items=rename(items,restaurant_id='catalog_restaurant_id');drivers=rename(drivers,status='driver_status')
orders['customer_zip_code']=orders.customer_zip_code.str.zfill(5)
customers['zip_code']=customers.zip_code.str.zfill(5);restaurants['zip_code']=restaurants.zip_code.str.zfill(5)
for df in [customers,restaurants]:df['state']=df.state.str.upper()
orders['customer_state']=orders.customer_state.str.upper()
staging=dict(stg_orders=orders,stg_customers=customers,stg_restaurants=restaurants,stg_menu_items=items,stg_drivers=drivers)
lines=orders.drop_duplicates().copy()
# Local fingerprint uses canonical Python JSON, not BigQuery TO_JSON_STRING encoding.
lines['order_line_key']=lines.apply(lambda row:key(row.to_json()),axis=1)
lines=lines.sort_values(['order_id','order_line_key'])
lines['line_number']=lines.groupby('order_id').cumcount()+1
lines['is_qty_outlier']=lines.quantity.eq(99);lines['discount_missing']=lines.discount_amount.isna()
hc=['order_datetime','customer_id','restaurant_id','driver_id','payment_method','order_status','order_tip']
assert lines.groupby('order_id')[hc].nunique(dropna=False).max().eq(1).all()
headers=lines[['order_id']+hc].drop_duplicates('order_id').rename(columns={'order_tip':'tip_amount'})
# Demonstration observation boundary; real snapshot assigns its execution timestamp.
observed='2026-12-18 00:00:00'
floor='1900-01-01 00:00:00';ceil='9999-12-31 00:00:00'
cust=customers[['customer_id','first_name','last_name','city','state','zip_code','signup_date','loyalty_tier']].copy()
cust['current_loyalty_tier']=cust.loyalty_tier
def versions(d,natural,key_col,unknown_fields):
    pre=d.copy();post=d.copy()
    for column,value in unknown_fields.items():pre[column]=value
    pre['effective_at']=floor;pre['expiration_at']=observed;pre['is_current']=False;pre['history_known']=False
    post['effective_at']=observed;post['expiration_at']=ceil;post['is_current']=True;post['history_known']=True
    pre[key_col]=pre[natural].map(lambda v:key(str(v)+'|prehistory'))
    post[key_col]=post[natural].map(lambda v:key(str(v)+'|demo_snapshot'))
    return pd.concat([pre,post],ignore_index=True)
dc=versions(cust,'customer_id','customer_key',{'loyalty_tier':'unknown'})
rest=restaurants.copy();rest['brand']=rest.restaurant_name.str.replace(r'\s*#\d+$','',regex=True)
rest['is_active']=rest.is_active.eq(1);rest['current_commission_rate']=rest.commission_rate;rest['current_is_active']=rest.is_active
dr=versions(rest,'restaurant_id','restaurant_key',{'commission_rate':None,'is_active':None})
di=items.copy();di['menu_item_key']=di.item_id.map(key);di['price_band']=di.base_price.map(lambda v:'under 10' if v<10 else '10 to under 20' if v<20 else '20+')
dd=drivers.copy();dd['driver_key']=dd.driver_id.map(key)
dates=pd.date_range(headers.order_datetime.min()[:10],headers.order_datetime.max()[:10])
dt=pd.DataFrame({'full_date':dates.strftime('%Y-%m-%d'),'date_key':dates.strftime('%Y%m%d').astype(int),'calendar_year':dates.year,'calendar_quarter':dates.quarter,'month_number':dates.month,'month_start':dates.to_period('M').to_timestamp().strftime('%Y-%m-%d'),'day_of_month':dates.day,'day_of_week':(dates.dayofweek+1)%7+1,'is_partial_month':(dates.to_period('M').to_timestamp()<dates.min())|(dates.to_period('M').end_time.normalize()>dates.max())})
ctx=headers[['payment_method','order_status']].drop_duplicates().copy();ctx['context_key']=(ctx.payment_method+'|'+ctx.order_status).map(key);ctx['payment_label']=ctx.payment_method.map({'apple_pay':'Apple Pay','paypal':'PayPal','card':'Card'});ctx['status_label']=ctx.order_status.str.title();ctx['is_delivered']=ctx.order_status.eq('delivered');ctx['is_cancelled']=ctx.order_status.eq('cancelled')
def temporal(h,d,natural,sk):
    h=h.merge(d[[natural,sk,'effective_at','expiration_at']],on=natural,how='left')
    return h[(h.order_datetime>=h.effective_at)&(h.order_datetime<h.expiration_at)].drop(columns=['effective_at','expiration_at'])
h=temporal(headers,dc,'customer_id','customer_key');h=temporal(h,dr,'restaurant_id','restaurant_key')
h=h.merge(dd[['driver_id','driver_key']],on='driver_id',how='left',validate='many_to_one')
h['full_date']=h.order_datetime.str[:10];h=h.merge(dt[['full_date','date_key']],on='full_date',how='left',validate='many_to_one')
h=h.merge(ctx[['payment_method','order_status','context_key']],on=['payment_method','order_status'],how='left',validate='many_to_one')
fk=['customer_key','restaurant_key','driver_key','date_key','context_key']
assert len(h)==len(headers) and h.order_id.is_unique and h[fk].notna().all().all()
fo=h[['order_id','order_datetime',*fk,'tip_amount']].copy()
fo['order_key']=fo.order_id.map(key);fo['order_count']=1;fo['cancelled_order_count']=h.order_status.eq('cancelled').astype(int);fo['tip_recorded_count']=fo.tip_amount.notna().astype(int)
fl=lines.merge(h[['order_id',*fk]],on='order_id',how='left',validate='many_to_one').merge(di[['item_id','menu_item_key','catalog_restaurant_id']],on='item_id',how='left',validate='many_to_one')
fl['recorded_gross_amount']=fl.recorded_line_total
fl['validated_gross_amount']=fl.recorded_line_total.where(~fl.is_qty_outlier,0)
approved=(~fl.is_qty_outlier)&fl.order_status.eq('delivered')
fl['delivered_gross_amount']=fl.recorded_line_total.where(approved,0)
fl['delivered_net_amount_est']=(fl.recorded_line_total-fl.discount_amount.fillna(0)).where(approved,0)
fl['line_count']=1;fl['menu_restaurant_mismatch']=fl.restaurant_id.ne(fl.catalog_restaurant_id)
marts=dict(dim_customer=dc,dim_restaurant=dr,dim_menu_item=di,dim_driver=dd,dim_date=dt,dim_order_context=ctx,fct_order_lines=fl,fct_orders=fo)
# Generic dbt test semantics independently checked on reconstructed local marts.
checks=[]
def check(name,ok):checks.append({'check':name,'status':'PASS' if bool(ok) else 'FAIL'})
for yfile in [root/'models/staging/staging.yml',root/'models/marts/marts.yml']:
    for model in yaml.safe_load(yfile.read_text())['models']:
        n=model['name'];d=(marts|staging)[n]
        for col in model['columns']:
            field=col['name']
            for test in col.get('data_tests',[]):
                name,config=next(iter(test.items()));s=d[field];args=config.get('arguments',config)
                if name=='unique':ok=s.dropna().is_unique
                elif name=='not_null':ok=s.notna().all()
                elif name=='accepted_values':ok=s.dropna().isin(args['values']).all()
                elif name=='relationships':
                    parent=re.search(r"ref\('([^']+)'\)",args['to'])[1];ok=s.dropna().isin(marts[parent][args['field']]).all()
                check(f'{n}.{field}.{name}',ok)
# Independent business checks corresponding to singular tests.
check('header_consistency',lines.groupby('order_id')[hc].nunique(dropna=False).max().eq(1).all())
check('line_reconciliation',((fl.quantity>0)&(fl.unit_price>0)&((fl.recorded_gross_amount-fl.quantity*fl.unit_price).abs()<.005)&(fl.discount_amount.isna()|fl.discount_amount.between(0,fl.recorded_gross_amount))&fl.is_qty_outlier.eq(fl.quantity.eq(99))&fl.validated_gross_amount.eq(fl.recorded_gross_amount.where(~fl.is_qty_outlier,0))&fl.discount_missing.eq(fl.discount_amount.isna())).all())
check('delivered_measure_rule',fl.delivered_gross_amount.eq(fl.recorded_gross_amount.where(approved,0)).all() and fl.delivered_net_amount_est.eq((fl.recorded_gross_amount-fl.discount_amount.fillna(0)).where(approved,0)).all())
check('line_grain_conservation',len(fl)==len(lines) and round(fl.recorded_gross_amount.sum(),2)==round(lines.recorded_line_total.sum(),2))
expected=orders.groupby('order_id').order_tip.first().sort_index();actual=fo.set_index('order_id').tip_amount.sort_index()
check('tip_order_reconciliation',expected.equals(actual))
check('order_key_resolution',len(h)==len(headers) and h.order_id.is_unique and h[fk].notna().all().all())
check('fact_order_measure_rule',fo.order_count.eq(1).all() and fo.cancelled_order_count.eq(h.order_status.eq('cancelled').astype(int)).all() and fo.tip_recorded_count.eq(fo.tip_amount.notna().astype(int)).all())
for name,df,natural in [('customer',dc,'customer_id'),('restaurant',dr,'restaurant_id')]:
    pos=df.sort_values([natural,'effective_at'])
    previous=pos.groupby(natural).expiration_at.shift()
    check(name+'_scd_intervals',pos.groupby(natural).is_current.sum().eq(1).all() and (pos.effective_at<pos.expiration_at).all() and (previous.isna()|previous.eq(pos.effective_at)).all() and ((~pos.history_known)==pos.effective_at.eq(floor)).all())
# Demonstrate a hypothetical Bronze -> Silver version on the real customer 12 without changing sources.
c12=dc.query('customer_id==12').sort_values('effective_at').copy()
assert c12.iloc[1].loyalty_tier=='bronze'
old=c12.iloc[1].copy();new=old.copy()
old['expiration_at']='2027-01-01 00:00:00';old['is_current']=False;new['customer_key']=key('12|demo_upgrade');new['loyalty_tier']='silver';new['effective_at']='2027-01-01 00:00:00';new['current_loyalty_tier']='silver'
example=pd.DataFrame([c12.iloc[0],old,new]);example['current_loyalty_tier']='silver'
example[['customer_id','customer_key','loyalty_tier','effective_at','expiration_at','is_current','history_known','current_loyalty_tier']].to_csv(out/'scd_hypothetical_example.csv',index=False)
check('hypothetical_scd_change',example.customer_key.is_unique and example.is_current.sum()==1 and example.iloc[1].expiration_at==example.iloc[2].effective_at)
# Execute submitted analytical SQL on locally reconstructed star (SQLite, not BigQuery).
con=sqlite3.connect(':memory:')
for name,d in marts.items():
    ddl=yaml.safe_load((root/'models/marts/marts.yml').read_text())['models']
    cols=[c['name'] for model in ddl if model['name']==name for c in model['columns']]
    d[cols].to_sql(name,con,index=False)
results={}
for i in range(1,4):
    sql=(root/f'analyses/q{i}.sql').read_text()
    sql=re.sub(r"\{\{ ref\('([^']+)'\) \}\}",r'\1',sql)
    result=pd.read_sql_query(sql,con)
    for col in result.columns:
        if 'sales' in col:result[col]=result[col].round(2)
    result.to_csv(out/f'q{i}_results.csv',index=False)
    results[f'q{i}']={'rows':len(result),'first_rows':result.head(5).to_dict('records')}
    check(f'q{i}_executed_sql',len(result)>0)
checks=pd.DataFrame(checks);checks.to_csv(out/'local_checks.csv',index=False)
stats={'source_lines':len(orders),'deduplicated_lines':len(fl),'orders':len(fo),'raw_gross':round(orders.recorded_line_total.sum(),2),'dedup_gross':round(fl.recorded_gross_amount.sum(),2),'validated_gross':round(fl.validated_gross_amount.sum(),2),'delivered_gross':round(fl.delivered_gross_amount.sum(),2),'delivered_net_est':round(fl.delivered_net_amount_est.sum(),2),'outlier_lines':int(fl.is_qty_outlier.sum()),'missing_discount_lines':int(fl.discount_missing.sum()),'menu_restaurant_mismatch_lines':int(fl.menu_restaurant_mismatch.sum()),'raw_tip_line_sum':round(orders.order_tip.sum(),2),'order_tip_sum':round(fo.tip_amount.sum(),2),'tip_known_orders':int(fo.tip_recorded_count.sum()),'cancelled_orders':int(fo.cancelled_order_count.sum()),'mart_rows':{n:len(d) for n,d in marts.items()},'local_checks_passed':int(checks.status.eq('PASS').sum()),'local_checks_total':len(checks),'query_results':results}
(out/'summary.json').write_text(json.dumps(stats,indent=2,default=str))
print(json.dumps(stats,indent=2,default=str))
if not checks.status.eq('PASS').all():print(checks.query("status=='FAIL'"));sys.exit(1)
