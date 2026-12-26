import {createClient} from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.49.4/+esm';
export const db=createClient('https://lrgzzduptigsbiwsalkq.supabase.co','sb_publishable_ZSgeWvgmZ3yJCJnCGJD0VA_KiYrFr5t');
function checked({data,error}){if(error)throw new Error(error.message);return data}
export async function signIn(email,password){return checked(await db.auth.signInWithPassword({email,password}))}
export async function signUp(email,password){return checked(await db.auth.signUp({email,password}))}
export async function signOut(){return checked(await db.auth.signOut())}
export async function catalog(){return checked(await db.from('catalog').select('id,name_ar,name_en,category,model_url,license,radius_m').eq('enabled',true).order('name_en').limit(1000))}
export async function nearby(west,south,east,north){let q=db.from('placements').select('id,asset_id,longitude,latitude,heading,created_at,catalog(model_url,name_ar)').gte('latitude',south).lte('latitude',north);q=west<=east?q.gte('longitude',west).lte('longitude',east):q.or('longitude.gte.'+west+',longitude.lte.'+east);return checked(await q.limit(2000))}
export async function place(asset,lon,lat,heading){return checked(await db.rpc('place_asset',{p_asset:asset,p_lon:lon,p_lat:lat,p_heading:heading}))}
export async function dailyUsed(){const {data:{user},error}=await db.auth.getUser();if(error)throw error;if(!user)return false;return checked(await db.from('placements').select('id').eq('owner_id',user.id).eq('build_day',new Date().toISOString().slice(0,10)).limit(1)).length>0}
