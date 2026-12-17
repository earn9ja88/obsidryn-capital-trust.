"use client";
import { useCallback, useEffect, useState } from "react";
import { createClient } from "@supabase/supabase-js";
import { ArrowLeft, ArrowDownLeft, ArrowUpRight, Plus, RefreshCw, Trash2, Users, Wallet } from "lucide-react";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
const sb = url && key ? createClient(url, key) : null;
const usd = (c:number) => new Intl.NumberFormat("en-US",{style:"currency",currency:"USD"}).format((c||0)/100);
type Account = {id:string;account_number:string;account_name:string;balance_cents:number;account_status:string};
type Beneficiary = {id:string;nickname:string;account_number:string;account_name:string;created_at:string};
type Tx = {id:string;transaction_type:string;amount_cents:number;status:string;reference:string;description:string|null;created_at:string};

export default function TransfersPage(){
 const [user,setUser]=useState<any>(null);
 const [accounts,setAccounts]=useState<Account[]>([]);
 const [beneficiaries,setBeneficiaries]=useState<Beneficiary[]>([]);
 const [transactions,setTransactions]=useState<Tx[]>([]);
 const [accountNumber,setAccountNumber]=useState("");
 const [nickname,setNickname]=useState("");
 const [beneficiaryId,setBeneficiaryId]=useState("");
 const [amount,setAmount]=useState("");
 const [description,setDescription]=useState("Internal test transfer");
 const [busy,setBusy]=useState(false);
 const [message,setMessage]=useState("");
 const [error,setError]=useState(false);

 const load=useCallback(async(uid:string)=>{
  if(!sb)return;
  const [a,b,t]=await Promise.all([
   sb.from("accounts").select("id,account_number,account_name,balance_cents,account_status").eq("user_id",uid).order("created_at",{ascending:true}),
   sb.from("beneficiaries").select("id,nickname,account_number,account_name,created_at").eq("user_id",uid).order("created_at",{ascending:false}),
   sb.from("transactions").select("id,transaction_type,amount_cents,status,reference,description,created_at").eq("user_id",uid).order("created_at",{ascending:false}).limit(12)
  ]);
  if(a.error||b.error||t.error){setError(true);setMessage(a.error?.message||b.error?.message||t.error?.message||"Unable to load transfer information.");return;}
  setAccounts(a.data||[]);setBeneficiaries(b.data||[]);setTransactions(t.data||[]);
  if(!beneficiaryId&&b.data?.[0])setBeneficiaryId(b.data[0].id);
 },[beneficiaryId]);

 useEffect(()=>{
  if(!sb){setMessage("Supabase is not configured. Add the project URL and publishable key.");setError(true);return;}
  sb.auth.getUser().then(({data})=>{setUser(data.user);if(data.user)void load(data.user.id)});
  const {data:{subscription}}=sb.auth.onAuthStateChange((_event,session)=>{setUser(session?.user||null);if(session?.user)void load(session.user.id);else{setAccounts([]);setBeneficiaries([]);setTransactions([])}});
  return()=>subscription.unsubscribe();
 },[load]);

 async function addBeneficiary(e:React.FormEvent){
  e.preventDefault();if(!sb)return;setBusy(true);setMessage("");setError(false);
  const {error:rpcError}=await sb.rpc("save_test_beneficiary",{p_account_number:accountNumber.trim(),p_nickname:nickname.trim()});
  if(rpcError){setMessage(rpcError.message);setError(true)}else{setMessage("Beneficiary saved. This account can now receive simulated internal transfers.");setAccountNumber("");setNickname("");if(user)await load(user.id)}
  setBusy(false);
 }
 async function removeBeneficiary(id:string){
  if(!sb)return;setBusy(true);const {error:delError}=await sb.from("beneficiaries").delete().eq("id",id);
  setMessage(delError?.message||"Beneficiary removed.");setError(Boolean(delError));if(user)await load(user.id);setBusy(false);
 }
 async function sendTransfer(e:React.FormEvent){
  e.preventDefault();if(!sb)return;
  const cents=Math.round(Number(amount)*100);
  if(!Number.isSafeInteger(cents)||cents<=0){setMessage("Enter a valid amount greater than zero.");setError(true);return;}
  if(cents>100000000){setMessage("The test transfer limit is $1,000,000.00.");setError(true);return;}
  setBusy(true);setMessage("");setError(false);
  const {data,error:rpcError}=await sb.rpc("submit_test_transfer",{p_beneficiary_id:beneficiaryId,p_amount_cents:cents,p_description:description.trim()||"Internal test transfer"});
  if(rpcError){setMessage(rpcError.message);setError(true)}else{setMessage("Simulated transfer posted successfully. Reference ID: "+String(data));setAmount("");if(user)await load(user.id)}
  setBusy(false);
 }
 const source=accounts.find(a=>a.account_status==="active");
 if(!user)return <div className="auth-wrap"><div className="auth-card"><div className="brand"><div className="brand-mark">O</div><div><b>OBSIDRYN</b><small>CAPITAL TRUST</small></div></div><h1>Sign in required</h1><p className="muted">Sign in to your customer portal before managing test beneficiaries or transfers.</p><a className="back-link" href="/"> <ArrowLeft size={15}/> Return to sign in</a></div></div>;
 return <div className="admin-wrap">
  <header className="admin-head"><div className="brand"><div className="brand-mark">O</div><div><b>OBSIDRYN</b><small>CAPITAL TRUST · TEST TRANSFERS</small></div></div><div className="head-actions"><span className="test-pill">SIMULATED USD ONLY</span><a className="secondary back-link" href="/"><ArrowLeft size={15}/> Dashboard</a></div></header>
  <main className="admin-main">
   <div className="warning"><Wallet/><div><b>Test transfer workspace</b><span>Transfers are simulated ledger entries between active OBSIDRYN test accounts. They do not move money and cannot reach external banks.</span></div></div>
   <div className="admin-title"><div><span className="eyebrow">CUSTOMER SERVICES</span><h1>Beneficiaries & transfers</h1></div><button className="secondary" onClick={()=>user&&load(user.id)} disabled={busy}><RefreshCw size={14}/> Refresh</button></div>
   {message&&<div className={error?"notice error-notice":"notice"}>{message}</div>}
   <div className="content-grid">
    <section className="panel"><h3><Wallet size={17}/> Sending account</h3>{source?<><div className="account-row"><div className="account-icon"><Wallet/></div><div><b>{source.account_name}</b><small>{source.account_number} · Active USD test account</small></div><strong>{usd(source.balance_cents)}</strong></div><p className="muted small-copy">Transfers use your first active USD test account. Only available simulated balance can be transferred.</p></>:<p className="muted">You need an active USD test account before you can transfer.</p>}</section>
    <section className="panel"><h3><Plus size={17}/> Add a beneficiary</h3><p className="muted small-copy">Enter another active OBSIDRYN test account number. The recipient account must already exist.</p><form className="stack" onSubmit={addBeneficiary}><label>Beneficiary nickname<input required minLength={2} maxLength={40} value={nickname} onChange={e=>setNickname(e.target.value)} placeholder="e.g. Business account"/></label><label>OBSIDRYN account number<input required value={accountNumber} onChange={e=>setAccountNumber(e.target.value.toUpperCase())} placeholder="OTXXXXXXXXXX" autoCapitalize="characters"/></label><button className="primary" disabled={busy||!accountNumber||!nickname}>{busy?"Please wait…":"Save beneficiary"}</button></form></section>
   </div>
   <div className="content-grid">
    <section className="panel"><h3><ArrowUpRight size={17}/> New internal transfer</h3>{beneficiaries.length?<form className="stack" onSubmit={sendTransfer}><label>Send to<select required value={beneficiaryId} onChange={e=>setBeneficiaryId(e.target.value)}><option value="">Choose beneficiary</option>{beneficiaries.map(b=><option key={b.id} value={b.id}>{b.nickname} · {b.account_number}</option>)}</select></label><label>Amount (USD)<input type="number" required min="0.01" max="1000000" step="0.01" value={amount} onChange={e=>setAmount(e.target.value)} placeholder="0.00"/></label><label>Transfer note<input maxLength={140} value={description} onChange={e=>setDescription(e.target.value)} placeholder="Purpose of transfer"/></label><button className="primary" disabled={busy||!source||!beneficiaryId||!amount}>{busy?"Processing…":"Post simulated transfer"}</button></form>:<p className="muted">Save an active OBSIDRYN account as a beneficiary before making a transfer.</p>}</section>
    <section className="panel"><h3><Users size={17}/> Saved beneficiaries</h3>{beneficiaries.length?beneficiaries.map(b=><div className="admin-row" key={b.id}><div><b>{b.nickname}</b><small>{b.account_name} · {b.account_number}</small></div><button className="danger" disabled={busy} onClick={()=>removeBeneficiary(b.id)}><Trash2 size={14}/> Remove</button></div>):<p className="muted">No beneficiaries saved.</p>}</section>
   </div>
   <section className="panel"><h3>Recent account activity</h3>{transactions.length?transactions.map(t=><div className="tx-row" key={t.id}><div className="tx-icon">{t.transaction_type==="deposit"?<ArrowDownLeft/>:<ArrowUpRight/>}</div><div className="tx-detail"><b>{t.description||t.transaction_type}</b><small>{new Date(t.created_at).toLocaleString()} · {t.reference}</small></div><div className="tx-amount"><b>{usd(t.amount_cents)}</b><small>{t.status}</small></div></div>):<p className="muted">No transactions have been recorded.</p>}</section>
   <footer>OBSIDRYN CAPITAL TRUST · TEST ENVIRONMENT ONLY</footer>
  </main>
 </div>;
}
