from pathlib import Path
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent
BANDS = ['0–30','31–90','91–180','181–365','366+']

def load_data():
    frames=[]
    for name in ['City_Hotel_H2.csv','Resort_Hotel_H1.csv']:
        f=pd.read_csv(ROOT/'data'/name, na_values=['NULL','NA','null'])
        f['booking_key']=[f'{name}:{i+1}' for i in range(len(f))]
        frames.append(f)
    d=pd.concat(frames,ignore_index=True)
    d['arrival_date']=pd.to_datetime(d.arrival_date_year.astype(str)+' '+d.arrival_date_month+' '+d.arrival_date_day_of_month.astype(str),format='%Y %B %d')
    d['arrival_month']=d.arrival_date.dt.to_period('M').dt.to_timestamp()
    d['total_nights']=d.stays_in_week_nights+d.stays_in_weekend_nights
    d['total_guests']=d.adults+d.children.fillna(0)+d.babies
    d['adr_clean']=d.adr.where(d.adr.between(0,1000))
    d['revenue_estimate']=d.adr_clean*d.total_nights
    d['cancelled_value']=d.revenue_estimate.where(d.is_canceled.eq(1),0)
    d['kept_value']=d.revenue_estimate.where(d.is_canceled.eq(0),0)
    d['lead_time_band']=pd.cut(d.lead_time,[-1,30,90,180,365,np.inf],labels=BANDS)
    lookup=pd.read_csv(ROOT/'data'/'country_lookup.csv',encoding='utf-8-sig').drop_duplicates('country_code')
    d['country_code']=d.country
    d=d.merge(lookup[['country_code','country_name']],on='country_code',how='left',validate='many_to_one')
    d['country_name']=d.country_name.fillna(d.country_code).fillna('Unknown').replace({'TÃ¼rkiye':'Türkiye','Korea, Republic of':'South Korea'})
    d['special_request']=d.total_of_special_requests
    return d

def divide(a,b):
    return a/b if b else np.nan

def metrics(d):
    c=d.is_canceled.eq(1); r=d.is_repeated_guest.eq(1)
    return dict(bookings=len(d),cancelled=int(c.sum()),rate=d.is_canceled.mean(),nights=d.total_nights.sum(),adr=d.adr_clean.mean(),lead=d.lead_time.mean(),no_show=d.reservation_status.eq('No-Show').mean(),repeat_cancel=d.loc[r,'is_canceled'].mean(),kept=d.kept_value.sum(),cancel_value=d.cancelled_value.sum(),value_rate=divide(d.cancelled_value.sum(),d.revenue_estimate.sum()),avg_cancel=divide(d.cancelled_value.sum(),c.sum()),guests=d.total_guests.sum(),stay=d.total_nights.mean(),repeat=d.is_repeated_guest.mean(),requests=d.special_request.mean())

def grouped(d,col):
    g=d.groupby(col,observed=True,dropna=False).agg(bookings=('is_canceled','size'),cancelled=('is_canceled','sum'),rate=('is_canceled','mean'),cancel_value=('cancelled_value','sum'),kept_value=('kept_value','sum'),stay=('total_nights','mean'),requests=('special_request','mean')).reset_index()
    g['value_rate']=g.cancel_value/(g.cancel_value+g.kept_value).replace(0,np.nan)
    return g
