import base64
import hmac
import html
import numpy as np
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
import streamlit as st
from analytics import ROOT, BANDS, load_data, metrics, grouped
from models import logistic, forecast, guest_groups, FEATURES, CATS, NUMS, risk

st.set_page_config(page_title='Hotel Analytics', page_icon='🏨', layout='wide', initial_sidebar_state='collapsed')
NAVY='#10253F'; TEAL='#1687A7'; RED='#B91C1C'; BLUE='#789DB8'; GOLD='#D4A467'
PAGES=['Home Page','About the Company','Bookings Overview','Cancellation Risk','Revenue at Risk','Guest & Booking Profile','Predictive Analysis']
SUBS=['Cancellation Monitoring | 2015–2017','Travel & Hospitality | Business Context','Booking Volume, Seasonality & Market Distribution | 2015–2017','Cancellation Patterns & Key Risk Indicators | 2015–2017','Estimated Financial Exposure & Cancellation Impact | 2015–2017','Guest Characteristics & Booking Behaviour | 2015–2017','Logistic Regression & Linear Regression | Historical demonstration']
LOGO=base64.b64encode((ROOT/'assets'/'logo.png').read_bytes()).decode()
st.markdown('''<style>
.block-container {padding-top:2rem; padding-bottom:2rem; max-width:1600px}
[data-testid="stHeader"] {background:transparent}
.brand {display:flex; align-items:center; gap:15px; padding:12px 16px; min-height:76px; background:linear-gradient(110deg,#071c34,#102e50); border-radius:12px; color:white; margin-bottom:10px}
.st-key-topnav {background:linear-gradient(110deg,#071c34,#102e50);border-radius:12px;padding:0 12px;margin-bottom:10px}.st-key-topnav .brand {background:transparent;margin:0;padding-left:0}.st-key-topnav div.stButton>button {background:#243e59;color:white;border:1px solid #8ca4bb;font-size:12px;padding:5px}.st-key-topnav div.stButton>button:hover {background:#1687a7;color:white}.st-key-topnav div.stButton>button:disabled {opacity:.4}.brand img {width:145px; max-width:28%; object-fit:contain}.brand h2 {font-size:clamp(20px,2.4vw,33px); color:white; margin:0;padding:0;line-height:1.15}.brand p {color:#dce8f1;font-size:13px;margin:6px 0 0}
.kpi {background:white;border:1px solid #e2e8f0;border-left:5px solid #1687a7; border-radius:10px; padding:16px 12px; min-height:104px; box-shadow:0 3px 9px #10253f0b;display:flex;align-items:center;gap:12px;margin:4px 0 12px}
.kpi.red {border-left-color:#b91c1c;background:#fff7f7}.kpi .sym {font-size:29px;color:#1687a7}.kpi.red .sym {color:#b91c1c}.kpi .label {font-size:13px;color:#475569;font-weight:600}.kpi .value {font-size:clamp(22px,2.6vw,34px);color:#10253f;font-weight:700;line-height:1.25}.kpi.red .value {color:#b91c1c}
[data-testid="stVerticalBlockBorderWrapper"] {background:white;border-radius:10px} div.stButton>button {border-radius:7px;font-weight:600} div.stButton>button:hover {border-color:#1687a7;color:#1687a7} .navlabel {color:#64748b;font-size:12px;margin-bottom:8px}
</style>''',unsafe_allow_html=True)

@st.cache_data
def data(): return load_data()
@st.cache_resource
def trained(): return logistic(data())
@st.cache_data
def forecasts(): return forecast(data())

def banner(title,sub):
    st.markdown(f'<div class="brand"><img src="data:image/png;base64,{LOGO}" alt="Hotel Analytics logo"><div style="border-left:1px solid #a8bbcd;padding-left:15px"><h2>{html.escape(title.upper())}</h2><p>{html.escape(sub)}</p></div></div>',unsafe_allow_html=True)

def login():
    banner('Hotel Booking Cancellation Monitoring','Secure sign-in • Local academic demonstration')
    _,col,_=st.columns([1,1.2,1]);
    with col:
        with st.form('login'):
            st.subheader('Sign in')
            u=st.text_input('Username'); p=st.text_input('Password',type='password')
            ok=st.form_submit_button('Login',use_container_width=True,type='primary')
        if ok:
            auth=st.secrets['auth_demo']
            if hmac.compare_digest(u.encode(),str(auth['username']).encode()) and hmac.compare_digest(p.encode(),str(auth['password']).encode()):
                st.session_state.logged_in=True; st.session_state.page=0; st.rerun()
            else: st.error('Incorrect username or password.')
        st.caption('Local demonstration only. Change the demo credentials before sharing; use production authentication for public deployment.')

if not st.session_state.get('logged_in',False):
    login(); st.stop()

if 'page' not in st.session_state: st.session_state.page=0

def go_page(i): st.session_state.page=i

def logout():
    st.session_state.clear(); st.session_state.logged_in=False

page=st.session_state.page
with st.sidebar:
    st.image(str(ROOT/'assets'/'logo.png'))
    st.caption('Signed in • Admin')
    for i,name in enumerate(PAGES): st.button(name,key=f'side{i}',use_container_width=True,on_click=go_page,args=(i,),type='primary' if page==i else 'secondary')
    st.button('Logout',on_click=logout,use_container_width=True)
# Navigation stays at the top, alongside the branded title.
with st.container(key="topnav"):
    h,n=st.columns([5,2],vertical_alignment='center')
    with h: banner(PAGES[page] if page else 'Hotel Booking Cancellation Monitoring',SUBS[page])
    with n:
        a,b,c,e=st.columns(4)
        a.button('‹ Prev',disabled=page==0,on_click=go_page,args=(max(0,page-1),),use_container_width=True,help='Previous page')
        b.button('Home',on_click=go_page,args=(0,),use_container_width=True)
        c.button('Next ›',disabled=page==len(PAGES)-1,on_click=go_page,args=(min(len(PAGES)-1,page+1),),use_container_width=True)
        e.button('Logout',on_click=logout,use_container_width=True)
st.caption(f'{page+1:02d} / {len(PAGES):02d}  ·  Hotel Analytics  |  Historical dataset')
try: full=data()
except Exception as exc: st.error(f'Unable to load source data: {exc}'); st.stop()

def fmt(v,kind='int'):
    if pd.isna(v): return '—'
    if kind=='pct': return f'{v:.2%}'
    if kind=='dec': return f'{v:,.2f}'
    if kind=='m': return f'{v/1e6:,.2f}M'
    return f'{v:,.0f}'

def cards(items):
    for col,(label,value,icon,red) in zip(st.columns(len(items)),items):
        with col: st.markdown(f'<div class="kpi {"red" if red else ""}"><div class="sym">{html.escape(icon)}</div><div><div class="label">{html.escape(label)}</div><div class="value">{html.escape(value)}</div></div></div>',unsafe_allow_html=True)

def filters(d, specs):
    mask=pd.Series(True,index=d.index); cols=st.columns(len(specs))
    for c,(field,label) in zip(cols,specs):
        with c:
            key=f'{page}_{field}'
            if field=='arrival_date':
                v=st.date_input(label,(d[field].min().date(),d[field].max().date()),min_value=d[field].min().date(),max_value=d[field].max().date(),key=key)
                if len(v)==2: mask &= d[field].between(pd.Timestamp(v[0]),pd.Timestamp(v[1]))
            elif field=='lead_time':
                lo,hi=int(d[field].min()),int(d[field].max()); v=st.slider(label,lo,hi,(lo,hi),key=key); mask &= d[field].between(*v)
            else:
                options=sorted(d[field].dropna().unique().tolist()); v=st.multiselect(label,options,placeholder='All',key=key)
                if v: mask &= d[field].isin(v)
    return d.loc[mask].copy()

def render(fig,title,pct=False,horizontal=False,money=False):
    fig.update_layout(title=dict(text=title,font=dict(size=17,color=NAVY),x=.02),height=310,margin=dict(l=10,r=18,t=48,b=20),font=dict(color=NAVY,size=12),paper_bgcolor='white',plot_bgcolor='white',legend=dict(orientation='h',y=-.22,x=0),xaxis_title=None,yaxis_title=None)
    fig.update_xaxes(showgrid=horizontal,gridcolor='#edf1f5',zeroline=False)
    fig.update_yaxes(showgrid=not horizontal,gridcolor='#edf1f5',zeroline=False)
    if pct:
        if horizontal: fig.update_xaxes(tickformat='.0%',rangemode='tozero')
        else: fig.update_yaxes(tickformat='.0%',rangemode='tozero')
    if money:
        if horizontal: fig.update_xaxes(tickformat='.2s')
        else: fig.update_yaxes(tickformat='.2s')
    with st.container(border=True): st.plotly_chart(fig,use_container_width=True,config={'displayModeBar':False})

def bars(g,col,val,title,color=TEAL,horizontal=True,pct=False,money=False,colors=None,dec=False):
    g=g.copy(); g[col]=g[col].astype(str)
    if horizontal: g=g.sort_values(val,ascending=True); fig=px.bar(g,x=val,y=col,orientation='h',hover_data=[x for x in ['bookings','cancelled'] if x in g and x!=val])
    else: fig=px.bar(g,x=col,y=val,hover_data=[x for x in ['bookings','cancelled'] if x in g and x!=val])
    labels=[fmt(v,'pct' if pct else 'm' if money else 'dec' if dec else 'int') for v in g[val]]
    marker=[colors.get(v,color) for v in g[col]] if colors else color
    fig.update_traces(marker_color=marker,text=labels,textposition='outside',cliponaxis=False,hovertemplate=None)
    fig.update_layout(showlegend=False)
    if len(g):
        maxv=g[val].max()
        if pd.notna(maxv) and maxv>0:
            if horizontal: fig.update_xaxes(range=[0,maxv*1.20])
            else: fig.update_yaxes(range=[0,maxv*1.22])
    render(fig,title,pct,horizontal,money)

def trend(g,val,title,color=TEAL,pct=False):
    fig=px.line(g,x='arrival_month',y=val,markers=True);fig.update_traces(line_color=color,line_width=2.5,marker_size=5);fig.update_xaxes(tickformat='%b %y',nticks=8);render(fig,title,pct)

def donut(g,col,title):
    fig=px.pie(g,names=col,values='bookings',hole=.60,color_discrete_sequence=[TEAL,'#174C77',BLUE,GOLD,'#64748B','#8DBFA8','#B8A1CC','#D1D5DB']);fig.update_traces(textinfo='percent',textposition='outside');render(fig,title); 

def table(g): st.dataframe(g,hide_index=True,use_container_width=True)

if page==0:
    m=metrics(full)
    cards([('Total Bookings',fmt(m['bookings']),'▤',False),('Cancellation Rate',fmt(m['rate'],'pct'),'% ',True),('Cancelled Booking Value',fmt(m['cancel_value'],'m'),'▧',True),('Average Daily Rate',fmt(m['adr'],'dec'),'◈',False)])
    st.subheader('Explore the dashboard suite')
    for row in [[(2,'▤','Booking volume, seasonality and market distribution'),(3,'⚠','Cancellation patterns and key risk indicators')],[(4,'◈','Estimated financial exposure and cancellation impact'),(5,'♙','Guest mix, stay patterns and preferences')]]:
        for col,(i,ico,desc) in zip(st.columns(2),row):
            with col,st.container(border=True):
                st.subheader(f'{ico}  {PAGES[i]}');st.write(desc);st.button('Open dashboard →',key=f'home{i}',on_click=go_page,args=(i,),use_container_width=True)
    a,b=st.columns(2);a.button('About the Company',on_click=go_page,args=(1,),use_container_width=True);b.button('Predictive Analysis',on_click=go_page,args=(6,),use_container_width=True)
    st.caption('Data: 119,390 historical reservation records from two anonymized Portuguese hotels. Estimated values are not verified cash revenue.')
elif page==1:
    st.subheader('About the Company / Hotel Business')
    st.write('The project examines two anonymized hotels in Portugal: a City Hotel and a Resort Hotel. Their actual corporate names are not supplied. Hotel Analytics is the project branding, not the name of a verified operating company.')
    a,b=st.columns(2)
    for col,name,desc in [(a,'City Hotel','Urban accommodation; monitor demand, cancellation patterns and room allocation.'),(b,'Resort Hotel','Leisure accommodation; monitor seasonality, length of stay and service requirements.')]:
        with col,st.container(border=True): st.subheader(name);st.write(desc);st.metric('Bookings',fmt((full.hotel==name).sum()))
    st.subheader('Business problem and objectives')
    st.write('Cancellations create uncertainty for room allocation, staffing, pricing and deposit policies. This project monitors cancellation rates, identifies booking characteristics associated with cancellations, estimates financial exposure, and explores guest behaviour.')
    st.write('Stakeholders: hotel managers and revenue managers, finance teams, front office and guest services. The goal is to support decisions about timely confirmations, deposit policy review and resource planning.')
    st.subheader('Data and methodology');st.write('Source: original City Hotel H2, Resort Hotel H1 and country lookup files. Arrival dates span July 2015 to August 2017. All original rows are retained to match the project baseline; ADR below zero or above 1,000 is excluded from estimated values. Missing child counts are treated as zero when calculating recorded guests.')
    st.info('The 31,994 flagged exact duplicate copies were an open project decision. The app retains them as in the PPT baseline. Recorded guests are not unique individuals; actual revenue and occupancy capacity are unavailable.')
elif page in (2,3,4,5):
    specs={2:[('arrival_date','Date Range'),('hotel','Hotel Type'),('customer_type','Customer Type'),('market_segment','Market Segment')],3:[('hotel','Hotel Type'),('deposit_type','Deposit Type'),('lead_time','Lead Time (Days)'),('country_name','Country')],4:[('arrival_date','Date Range'),('hotel','Hotel Type'),('market_segment','Market Segment'),('reserved_room_type','Reserved Room Type')],5:[('country_name','Country'),('customer_type','Customer Type'),('meal','Meal Plan'),('reserved_room_type','Reserved Room Type')]}
    d=filters(full,specs[page]);m=metrics(d)
    st.caption(f'{len(d):,} records match the selected filters. Empty slicers mean All.')
    if d.empty: st.warning('No bookings match these filters. Clear or change the slicers.');st.stop()
    if page==2:
        cards([('Total Bookings',fmt(m['bookings']),'▤',False),('Total Booked Room Nights',fmt(m['nights']),'▥',False),('Average Daily Rate',fmt(m['adr'],'dec'),'◈',False),('Average Lead Time (Days)',fmt(m['lead'],'dec'),'◷',False)])
        a,b=st.columns(2)
        with a: trend(grouped(d,'arrival_month'),'bookings','Monthly Booking Trend')
        with b: bars(grouped(d,'hotel'),'hotel','bookings','Bookings by Hotel Type',horizontal=False,colors={'City Hotel':TEAL,'Resort Hotel':BLUE})
        a,b=st.columns(2)
        with a: donut(grouped(d,'market_segment'),'market_segment','Bookings by Market Segment')
        with b: bars(grouped(d,'country_name').nlargest(5,'bookings'),'country_name','bookings','Top 5 Countries by Bookings')
    elif page==3:
        cards([('Cancellation Rate',fmt(m['rate'],'pct'), '%',True),('Cancelled Bookings',fmt(m['cancelled']),'×',True),('No-Show Rate',fmt(m['no_show'],'pct'),'♙',False),('Repeat Guest Cancellation Rate',fmt(m['repeat_cancel'],'pct'),'↻',True)])
        a,b=st.columns(2)
        with a: trend(grouped(d,'arrival_month'),'rate','Monthly Cancellation Rate Trend',RED,True)
        with b: bars(grouped(d,'lead_time_band'),'lead_time_band','rate','Cancellation Rate by Lead Time Band',RED,pct=True,colors=dict(zip(BANDS,['#FCA5A5','#F87171','#DC2626','#B91C1C','#991B1B'])))
        a,b=st.columns(2)
        with a: bars(grouped(d,'deposit_type').sort_values('rate',ascending=False),'deposit_type','rate','Cancellation Rate by Deposit Type',RED,horizontal=False,pct=True,colors={'Non Refund':'#991B1B','No Deposit':'#F87171','Refundable':'#FCA5A5'})
        with b:
            g=grouped(d,'country_name');g=g[g.bookings>=100].nlargest(5,'rate')
            if g.empty: st.info('No country has 100 bookings under these filters.')
            else: bars(g,'country_name','rate','Top 5 Countries by Cancellation Rate',RED,pct=True)
            st.caption('Minimum 100 bookings within the selected filters; hover for counts.')
    elif page==4:
        cards([('Estimated Kept Booking Value',fmt(m['kept'],'m'),'◈',False),('Cancelled Booking Value',fmt(m['cancel_value'],'m'),'×',True),('Cancelled Booking Value (%)',fmt(m['value_rate'],'pct'),'%',True),('Avg. Cancelled Booking Value',fmt(m['avg_cancel'],'dec'),'▧',False)])
        a,b=st.columns(2)
        with a:
            g=grouped(d,'arrival_month');fig=go.Figure([go.Bar(x=g.arrival_month,y=g.kept_value,name='Estimated Kept Value',marker_color=TEAL),go.Bar(x=g.arrival_month,y=g.cancel_value,name='Cancelled Value',marker_color=RED)]);fig.update_layout(barmode='stack');fig.update_xaxes(tickformat='%b %y',nticks=8);render(fig,'Monthly Booking Value & Cancellation Impact',money=True)
        with b: bars(grouped(d,'country_name').nlargest(5,'cancel_value'),'country_name','cancel_value','Top 5 Countries by Cancelled Booking Value',RED,money=True)
        a,b=st.columns(2)
        with a: bars(grouped(d,'market_segment'),'market_segment','cancel_value','Cancelled Booking Value by Market Segment',RED,money=True)
        with b,st.container(border=True):
            st.subheader('Financial Exposure by Hotel Type');g=grouped(d,'hotel'); g=pd.concat([g,pd.DataFrame([dict(hotel='Total',bookings=m['bookings'],cancelled=m['cancelled'],cancel_value=m['cancel_value'],value_rate=m['value_rate'])])],ignore_index=True)
            out=g[['hotel','bookings','cancelled','cancel_value','value_rate']].copy();out.columns=['Hotel Type','Bookings','Cancelled','Cancelled Value','Value %'];out['Cancelled Value']=out['Cancelled Value'].map(lambda x:fmt(x,'m'));out['Value %']=out['Value %'].map(lambda x:fmt(x,'pct'));table(out)
        st.caption('Value = cleaned ADR × booked nights. Cancelled value share = cancelled value / (kept value + cancelled value). No-show records are included in cancellations; no claim of realized revenue loss.')
    else:
        cards([('Total Recorded Guests',fmt(m['guests']),'♙',False),('Average Stay Nights',fmt(m['stay'],'dec'),'▥',False),('Repeat Guest Rate',fmt(m['repeat'],'pct'),'↻',False),('Average Special Requests',fmt(m['requests'],'dec'),'♧',False)])
        a,b=st.columns(2)
        with a: bars(grouped(d,'country_name').nlargest(5,'bookings'),'country_name','bookings','Top 5 Countries by Bookings')
        with b: bars(grouped(d,'hotel').sort_values('stay',ascending=False),'hotel','stay','Average Stay Nights by Hotel Type',horizontal=False,dec=True,colors={'City Hotel':TEAL,'Resort Hotel':BLUE})
        a,b=st.columns(2)
        with a: donut(grouped(d,'meal'),'meal','Bookings by Meal Plan')
        with b: bars(grouped(d,'customer_type').sort_values('requests',ascending=False),'customer_type','requests','Average Special Requests by Customer Type',horizontal=False,dec=True)
        st.caption('Recorded guests = adults + children + babies across reservations, including cancellations. Repeat guest rate is the share of reservations marked repeated, not a unique-person retention rate. Meal codes: BB bed & breakfast; HB half board; SC self catering; FB full board.')
    st.download_button('Export filtered booking records (CSV)',d.to_csv(index=False).encode('utf-8'),'filtered_bookings.csv','text/csv',key=f'download{page}')
else:
    st.info('Historical predictive demonstration only. Models train on the entire historical dataset, not the descriptive page slicers. No random forest, clustering, or advanced ML. Holdout: May–August 2017 arrivals.')
    tab1,tab2,tab3=st.tabs(['Cancellation likelihood • Logistic Regression','Monthly forecasts • Linear Regression','Guest groups & recommendations'])
    with tab1:
        with st.spinner('Training logistic regression on historical bookings…'): model,s,cm,hold,train_n=trained()
        st.caption(f'Training records: {train_n:,} | Holdout records: {len(hold):,} | Classification threshold: 0.50')
        cards([(k,fmt(v,'pct' if k!='ROC AUC' else 'dec'),'◈',False) for k,v in s.items()])
        a,b=st.columns(2)
        with a:
            counts=hold.groupby('risk').agg(bookings=('risk','size'),actual_rate=('is_canceled','mean')).reindex(['Low','Medium','High']).fillna(0).reset_index();bars(counts,'risk','bookings','Holdout Bookings by Predicted Risk',horizontal=False,colors={'Low':'#1687A7','Medium':'#D4A467','High':'#B91C1C'})
        with b: bars(counts,'risk','actual_rate','Observed Cancellation Rate by Predicted Risk',horizontal=False,pct=True,colors={'Low':'#1687A7','Medium':'#D4A467','High':'#B91C1C'})
        st.caption('Low ≤25%; Medium >25% to 50%; High >50%. Project thresholds, not industry standards.')
        st.metric('Share of holdout bookings rated High',fmt((hold.risk=='High').mean(),'pct'))
        with st.expander('Confusion matrix and model inputs'):
            st.dataframe(pd.DataFrame(cm,index=['Actual kept','Actual cancelled'],columns=['Predicted kept','Predicted cancelled']));st.write(', '.join(FEATURES));st.caption('Post-booking fields and country are excluded. Arrival-date splitting does not fully simulate booking-time availability; verify inputs before operational use.')
        st.subheader('Check a new booking scenario')
        with st.form('predict'):
            values={}; cols=st.columns(3)
            for i,f in enumerate(CATS):
                with cols[i%3]: values[f]=st.selectbox(f.replace('_',' ').title(),sorted(full[f].dropna().unique()))
            with cols[0]: values['lead_time']=st.number_input('Lead time (days)',0,737,60);values['total_nights']=st.number_input('Stay nights',0,100,3);values['adr_clean']=st.number_input('Daily room rate',0.,1000.,100.)
            with cols[1]: values['adults']=st.number_input('Adults',0,55,2);values['children']=st.number_input('Children',0,10,0);values['babies']=st.number_input('Babies',0,10,0)
            with cols[2]: values['is_repeated_guest']=int(st.checkbox('Repeat guest'));values['previous_cancellations']=st.number_input('Previous cancellations',0,100,0);values['previous_bookings_not_canceled']=st.number_input('Previous kept bookings',0,100,0)
            values['total_guests']=values['adults']+values['children']+values['babies']
            submit=st.form_submit_button('Estimate cancellation likelihood',type='primary')
        if submit:
            if values['total_guests']==0 or values['total_nights']==0: st.warning('Enter at least one guest and one night for a meaningful booking scenario.')
            else:
                p=model.predict_proba(pd.DataFrame([values])[FEATURES])[0,1];r=risk(np.array([p]))[0];st.session_state['prediction_result']=(float(p),str(r))
        if 'prediction_result' in st.session_state:
            p,r=st.session_state['prediction_result'];st.metric('Estimated cancellation likelihood',fmt(p,'pct'));st.write(f'Risk category: **{r}**');st.caption('Use as a reminder-review aid, never to deny bookings or make automatic overbooking decisions.')
        st.subheader('Historical confirmation review queue');sel=st.selectbox('Risk filter',['High','Medium','Low','All']);q=hold if sel=='All' else hold[hold.risk==sel];q=q.sort_values('probability',ascending=False);st.dataframe(q.head(100),hide_index=True,use_container_width=True,column_config={'probability':st.column_config.NumberColumn('Probability (0–1)',format='%.3f')});st.download_button('Export selected review queue',q.to_csv(index=False).encode(),'historical_risk_queue.csv','text/csv')
    with tab2:
        actual,future,comp,score=forecasts()
        st.caption('Linear regression uses a time trend and month-of-year sine/cosine terms. Next season means September–November 2017, not the present.')
        cards([('Projected Bookings · 3 months',fmt(future.bookings.round().sum()),'▤',False),('Projected Cancelled Value · 3 months',fmt(future.cancel_value.sum(),'m'),'◈',True)])
        for target,title in [('bookings','Monthly Bookings Forecast'),('cancel_value','Estimated Cancelled Booking Value Forecast')]:
            fig=go.Figure();fig.add_scatter(x=actual.arrival_month,y=actual[target],name='Historical actual',line=dict(color=TEAL),mode='lines+markers');fig.add_scatter(x=comp[target].arrival_month,y=comp[target].prediction,name='Holdout prediction',line=dict(color=GOLD,dash='dash'),mode='lines+markers');fig.add_scatter(x=future.arrival_month,y=future[target],name='Next-season forecast',line=dict(color=RED,dash='dash'),mode='lines+markers');render(fig,title,money=target=='cancel_value');st.write('Holdout metrics: '+ ' | '.join(f'{k}: {v:,.2f}' for k,v in score[target].items()))
        f=future.copy();f['arrival_month']=f.arrival_month.dt.strftime('%b %Y');f['bookings']=f.bookings.round().astype(int);f['cancel_value']=f.cancel_value.round(2);table(f.rename(columns={'arrival_month':'Arrival Month','bookings':'Projected Bookings','cancel_value':'Estimated Cancelled Value'}));st.download_button('Export forecast CSV',f.to_csv(index=False).encode(),'historical_forecast.csv','text/csv')
        st.warning('Only 26 observed months; forecasts have no prediction intervals and are not current business forecasts.')
    with tab3:
        g=guest_groups(full);bars(g,'party','bookings','Guest Party Groups (Business Rules)',horizontal=False);st.dataframe(g,hide_index=True,use_container_width=True,column_config={'rate':st.column_config.NumberColumn('Cancellation rate (0–1)',format='%.3f')});st.caption('Family, group and solo labels use party composition, not clustering. Business travel cannot be established from these fields.')
        st.subheader('Recommended actions');st.write('Review high-lead-time bookings for confirmation reminders; investigate deposit and market-segment patterns without assuming causation; prioritize high-volume financial exposure; plan staffing and rooms using historical arrival demand and stay length. Test policy changes before rolling them out. Do not recommend an overbooking quantity without capacity and displacement-cost data.')
