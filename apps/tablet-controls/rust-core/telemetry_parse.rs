// Standalone candidate: no I/O, allocations or timers; integration requires recovered installed source.
pub const POWER_REQUIRED:u32=0x1858;
#[derive(Debug,PartialEq)]
pub struct Power {pub round:u32,pub watts_mw:i64,pub percent:Option<u16>,pub online:bool}
fn first_num<T:core::str::FromStr>(s:&str)->Option<T>{s.split_whitespace().next()?.parse().ok()}
fn after<'a>(s:&'a str,t:&str)->Option<&'a str>{Some(s.split_once(t)?.1)}
pub fn parse_power(s:&str)->Option<Power>{
    let round:u32=first_num(s.strip_prefix("round ")?.split_once(',')?.0)?;
    let valid=u32::from_str_radix(after(s,", valid ")?.trim(),16).ok()?;
    if round==0 || valid&POWER_REQUIRED!=POWER_REQUIRED || valid&!0x1fff !=0 {return None}
    let vm:i64=first_num(after(s,", port ")?)?;
    let im:i64=first_num(after(s,", port ")?.split_once(" mV ")?.1)?;
    let vb:i64=first_num(after(s,", battery ")?)?;
    let ib:i64=first_num(after(s,", battery ")?.split_once(" mV ")?.1)?;
    let sum:i64=first_num(after(s,", sum ")?)?;
    let online:i32=first_num(after(s,", online ")?.split_once(',')?.0)?;
    if !matches!(online,0|1) || !(2_000..=10_000).contains(&vb) || !(0..=30_000).contains(&vm) || !(0..=15_000).contains(&im) || !(-20_000..=20_000).contains(&ib) || !(0..=100_000).contains(&sum) {return None}
    if online==1 && vm==0{return None}
    if vm*im/1000+vb*ib/1000!=sum{return None}
    let pct=if valid&4!=0{let p:u16=first_num(after(s," uAh, ")?)?;if p>10000{return None}Some(p)}else{None};
    Some(Power{round,watts_mw:sum,percent:pct,online:online==1})
}
/// Charging text temperature is syntax-only: no validity bitmap or round in this endpoint.
pub fn parse_charge_temperature_unvalidated(s:&str)->Option<i32>{
    let head=s.split_once(" cC").map(|x|x.0)?;
    let (_,last)=head.rsplit_once(',')?;
    let t:i32=last.trim().parse().ok()?;
    if (-4000..=15000).contains(&t)&&t!=0{Some(t)}else{None}
}
/// Author's actual IOPMPowerSource Temperature property is removed on missing GET.
/// Do not pass compatibility pack/bank Temperature (may be fabricated fallback 3000).
pub fn battery_deci_kelvin_to_centi_c(raw:Option<i32>)->Option<i32>{
    let c=raw?.checked_mul(10)?.checked_sub(27315)?;
    if (-4000..=15000).contains(&c){Some(c)}else{None}
}
#[derive(Debug,PartialEq)]
pub enum PowerSource {Cache,Unavailable}
pub fn passive_source(cache_available:bool)->PowerSource{
    if cache_available{PowerSource::Cache}else{PowerSource::Unavailable}
}
#[derive(Debug,PartialEq)]
pub struct Thermal{pub ticks:u64,pub soc:Option<i32>,pub cpu:Option<i32>,pub gpu:Option<i32>,pub counts:[u32;3]}
pub fn parse_thermal(b:&[u8],now_ticks:u64,max_age_ticks:u64)->Option<Thermal>{
    if b.len()!=40{return None}
    let n=|i|u32::from_le_bytes(b[i..i+4].try_into().unwrap());
    if n(0)!=1||n(4)!=40{return None}
    let ticks=u64::from_le_bytes(b[8..16].try_into().ok()?);
    if ticks==0||now_ticks.checked_sub(ticks)?>max_age_ticks{return None}
    let counts=[n(28),n(32),n(36)];
    if counts[0]>44||counts[1]>15||counts[2]>8||counts[1]+counts[2]>counts[0]{return None}
    let decode=|val:u32,count:u32|->Option<Option<i32>> {
        let i=val as i32;
        if count==0 {if i==i32::MIN{Some(None)}else{None}}
        else if (-400..=1500).contains(&i){Some(Some(i))}else{None}
    };
    Some(Thermal{ticks,soc:decode(n(16),counts[0])?,cpu:decode(n(20),counts[1])?,gpu:decode(n(24),counts[2])?,counts})
}
#[cfg(test)]
mod test{
use super::*;
const P:&str="round 3, port 5000 mV 600 mA 3000 mW, battery 4200 mV 0 mA 0 mW out, sum 3000 mW, charge 6550000 uAh, 10000 per 10000, online 1, valid 1fff";
#[test] fn valid(){assert_eq!(parse_power(P).unwrap().watts_mw,3000)}
#[test] fn masks(){for bit in [3,4,6,11,12]{assert!(parse_power(&P.replace("1fff",&format!("{:x}",0x1fff & !(1<<bit)))).is_none());}}
#[test] fn missing_and_bad(){assert!(parse_power(&P.replace(", valid 1fff","")).is_none());assert!(parse_power(&P.replace("sum 3000","sum 3999")).is_none())}
#[test] fn percent_optional(){assert_eq!(parse_power(&P.replace("1fff","1ffb")).unwrap().percent,None)}
#[test] fn temperature_syntax(){assert_eq!(parse_charge_temperature_unvalidated("port 5000 mV 300 mA, 3100 cC; watch 1: sleeps 2; 300 mA learned"),Some(3100));assert_eq!(parse_charge_temperature_unvalidated("3100 cC"),None);assert_eq!(parse_charge_temperature_unvalidated("port 5000 mV 300 mA, 0 cC; watch"),None)}
#[test] fn battery_native(){assert_eq!(battery_deci_kelvin_to_centi_c(Some(3041)),Some(3095));assert_eq!(battery_deci_kelvin_to_centi_c(None),None);}
#[test] fn no_legacy_fallback(){assert_eq!(passive_source(false),PowerSource::Unavailable);}
#[test] fn thermal_wire(){let mut b=Vec::new();for v in [1u32,40,50,0,930,820,i32::MIN as u32,35,14,0]{b.extend(v.to_le_bytes());}let t=parse_thermal(&b,51,5).unwrap();assert_eq!(t.cpu,Some(820));assert_eq!(t.gpu,None);assert!(parse_thermal(&b,100,5).is_none());assert!(parse_thermal(&b[..39],51,5).is_none());}
}

#[no_mangle]
pub unsafe extern "C" fn tc_power_cached_v2(data:*const u8,len:usize,out:*mut i64)->i32 {
 if data.is_null()||out.is_null()||len>1024{return 0}
 let Ok(s)=core::str::from_utf8(core::slice::from_raw_parts(data,len)) else{return 0};
 let Some(p)=parse_power(s) else{return 0};
 core::slice::from_raw_parts_mut(out,4).copy_from_slice(&[p.round as i64,p.watts_mw,p.percent.map(|x|x as i64).unwrap_or(-1),p.online as i64]);1
}
#[no_mangle]
pub unsafe extern "C" fn tc_thermal_cached_v1(data:*const u8,len:usize,now:u64,age:u64,out:*mut i64)->i32 {
 if data.is_null()||out.is_null()||len!=40{return 0}
 let Some(t)=parse_thermal(core::slice::from_raw_parts(data,len),now,age) else{return 0};
 core::slice::from_raw_parts_mut(out,6).copy_from_slice(&[t.soc.unwrap_or(i32::MIN) as i64,t.cpu.unwrap_or(i32::MIN) as i64,t.gpu.unwrap_or(i32::MIN) as i64,t.counts[0] as i64,t.counts[1] as i64,t.counts[2] as i64]);1
}

#[cfg(test)] mod ffi_tests {
 use super::*;
 #[test] fn ffi_power_valid_and_invalid() {
  let text=b"round 3, port 5000 mV 600 mA 3000 mW, battery 4200 mV 0 mA 0 mW out, sum 3000 mW, charge 6550000 uAh, 10000 per 10000, online 1, valid 1fff";
  let mut o=[0i64;4];assert_eq!(unsafe{tc_power_cached_v2(text.as_ptr(),text.len(),o.as_mut_ptr())},1);assert_eq!(o,[3,3000,10000,1]);
  let x=b"invalid";assert_eq!(unsafe{tc_power_cached_v2(x.as_ptr(),x.len(),o.as_mut_ptr())},0);assert_eq!(o,[3,3000,10000,1]);
 }
 #[test] fn ffi_thermal_valid_and_stale() {
  let mut b=Vec::new();for v in [1u32,40,50,0,930,820,i32::MIN as u32,35,14,0]{b.extend(v.to_le_bytes());}
  let mut o=[0i64;6];assert_eq!(unsafe{tc_thermal_cached_v1(b.as_ptr(),b.len(),51,5,o.as_mut_ptr())},1);assert_eq!(o,[930,820,i32::MIN as i64,35,14,0]);
  assert_eq!(unsafe{tc_thermal_cached_v1(b.as_ptr(),b.len(),100,5,o.as_mut_ptr())},0);
 }
}
