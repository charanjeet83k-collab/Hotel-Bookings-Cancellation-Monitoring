import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.pipeline import Pipeline
from sklearn.linear_model import LogisticRegression, LinearRegression
from sklearn.metrics import accuracy_score, precision_score, recall_score, f1_score, roc_auc_score, confusion_matrix, mean_absolute_error, mean_squared_error, r2_score

# Country excluded from the operational model to avoid nationality-based targeting.
CATS=['hotel','market_segment','distribution_channel','deposit_type','customer_type','meal','reserved_room_type']
NUMS=['lead_time','total_nights','total_guests','adults','children','babies','is_repeated_guest','previous_cancellations','previous_bookings_not_canceled','adr_clean']
FEATURES=CATS+NUMS
CUTOFF=pd.Timestamp('2017-05-01')

def risk(p):
    return np.where(p<=.25,'Low',np.where(p<=.50,'Medium','High'))

def logistic(d):
    train=d[d.arrival_date<CUTOFF]; test=d[d.arrival_date>=CUTOFF]
    prep=ColumnTransformer([('cat',Pipeline([('impute',SimpleImputer(strategy='most_frequent')),('encode',OneHotEncoder(handle_unknown='ignore'))]),CATS),('num',Pipeline([('impute',SimpleImputer(strategy='median')),('scale',StandardScaler())]),NUMS)])
    model=Pipeline([('prep',prep),('regression',LogisticRegression(max_iter=2500,random_state=42))])
    model.fit(train[FEATURES],train.is_canceled)
    p=model.predict_proba(test[FEATURES])[:,1]; y=test.is_canceled; pred=(p>=.50).astype(int)
    stats={'Accuracy':accuracy_score(y,pred),'Precision':precision_score(y,pred,zero_division=0),'Recall':recall_score(y,pred,zero_division=0),'F1':f1_score(y,pred,zero_division=0),'ROC AUC':roc_auc_score(y,p)}
    out=test[['booking_key','hotel','arrival_date','is_canceled','lead_time','market_segment','deposit_type']].copy()
    out['probability']=p; out['risk']=risk(p); out['action']=out.risk.map({'High':'Review confirmation / reminder','Medium':'Consider routine reminder','Low':'Standard workflow'})
    return model,stats,confusion_matrix(y,pred,labels=[0,1]),out,len(train)

def forecast(d):
    m=d.groupby('arrival_month').agg(bookings=('is_canceled','size'),cancel_value=('cancelled_value','sum')).reset_index().sort_values('arrival_month')
    base=m.arrival_month.min().to_period('M').ordinal
    def features(dates):
        dates=pd.DatetimeIndex(dates); idx=dates.to_period('M').asi8-base
        return np.column_stack([idx,np.sin(2*np.pi*dates.month/12),np.cos(2*np.pi*dates.month/12)])
    x=features(m.arrival_month); mask=m.arrival_month<CUTOFF
    future=pd.DataFrame({'arrival_month':pd.date_range(m.arrival_month.max()+pd.offsets.MonthBegin(1),periods=3,freq='MS')})
    comparisons={}; stats={}
    for target in ['bookings','cancel_value']:
        model=LinearRegression().fit(x[mask],m.loc[mask,target]); p=np.maximum(0,model.predict(x[~mask]))
        y=m.loc[~mask,target]; stats[target]={'MAE':mean_absolute_error(y,p),'RMSE':np.sqrt(mean_squared_error(y,p)),'R²':r2_score(y,p)}
        comparisons[target]=pd.DataFrame({'arrival_month':m.loc[~mask,'arrival_month'],'prediction':p})
        model.fit(x,m[target]); future[target]=np.maximum(0,model.predict(features(future.arrival_month)))
    return m,future,comparisons,stats

def guest_groups(d):
    a=d.adults; family=(d.children.fillna(0)+d.babies)>0
    out=d.assign(party=np.select([family,a>=3,a==1,a==2],['Family with children','Group (3+ adults)','Solo adult','Two adults'],default='Other'))
    return out.groupby('party').agg(bookings=('is_canceled','size'),rate=('is_canceled','mean')).reset_index()
