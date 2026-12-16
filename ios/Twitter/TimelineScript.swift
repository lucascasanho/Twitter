// Runs before page code. Only process existing first-party timeline responses.
// Never issue requests or inspect request headers, cookies or form fields.
enum TimelineScript {
    static let source = #"""
(() => {
  'use strict';
  const hosts = ['x.com','twitter.com','www.x.com','www.twitter.com'];
  if (location.protocol !== 'https:' || !hosts.includes(location.hostname) || window.__classicTimeline) return;
  const media = new Map();
  const byAsset = new Map();
  function assetKey(raw) {
    if (typeof raw !== 'string') return;
    const path = raw.match(/^https:\/\/(?:video|pbs)\.twimg\.com\/([^?#]+)/i)?.[1];
    return path?.match(/^(?:ext_tw_video|amplify_video)(?:_thumb)?\/(\d+)\//)?.[1]
      || path?.match(/^tweet_video(?:_thumb)?\/([\w-]+)(?:\.|$)/)?.[1];
  }
  function index(map,key,value,limit) {
    if (!key) return;
    map.delete(key);
    map.set(key,value);
    if (map.size > limit) map.delete(map.keys().next().value);
  }
  const stats = { removed:0, breaks:0, failed:0, reordered:0, duplicates:0, suggestions:0 };
  let options = { hidePromoted:true, hidePremium:true, preferFollowing:true, hideRecommendations:true };
  const shares = new Map(), chronological = new Map();
  const received=new Map();
  const counts=new Map();
  function rememberCounts(user,viewer=false) {
    const handle=(user?.core?.screen_name || user?.legacy?.screen_name || user?.screen_name || '');
    if(typeof handle!=='string' || !/^\w{1,15}$/.test(handle)) return;
    const owner=handle.toLowerCase();
    if(!viewer && owner!==document.documentElement?.dataset.classicViewer &&
        location.pathname.toLowerCase().replace(/\/$/,'')!=='/'+owner) return;
    const info=user.legacy || user;
    const following=info.friends_count,followers=info.followers_count;
    if(![following,followers].every(n=>Number.isSafeInteger(n) && n>=0)) return;
    index(counts,owner,{following,followers,at:Date.now()},3);
    document.dispatchEvent(new Event('classic-counts'));
  }
  let revision=0, windowIDs=[];
  function clearLatest() {
    windowIDs=[];
    chronological.clear(); received.clear();
    if(document.documentElement) delete document.documentElement.dataset.classicLatest;
  }
  function invalidate() {
    clearLatest();
    shares.clear(); media.clear(); byAsset.clear();
  }
  function batch() {
    const root=document.documentElement, owner=root?.dataset.classicAccount;
    if(!owner || !/^\/home\/?$/.test(location.pathname) || !['following','recent'].includes(root.dataset.classicFeed)) return null;
    return {owner,revision,windowIDs,tweets:[...received.values()].slice(-250)};
  }
  window.__classicTimeline = {
    stats, lookup:id => media.get(id), assetKey, forAsset:key => byAsset.get(key),
    share:id => shares.get(id), recent:id => chronological.has(id),
    clearShares:invalidate, clearLatest, batch,
    counts:owner=>counts.get(owner), clearCounts:()=>counts.clear(),
    update:next => { options = {...options,...next}; }
  };
  function eligible(raw) {
    if (!raw || /^\/(?:i\/flow|login|signup|account|messages|i\/chat)(?:\/|$)/i.test(location.pathname)) return false;
    try {
      const u = new URL(raw);
      return u.protocol === 'https:' && [...hosts,'api.x.com','api.twitter.com'].includes(u.hostname)
        && /timeline|home|tweet|search|explore|profile|userbyscreenname|viewer|recommend|thread|video|media|conversation|listlatest|bookmarks|communities|trends/i.test(u.pathname)
        && !/auth|login|messages|\/dm\/|settings|upload|create|delete|update|mutation/i.test(u.pathname);
    } catch { return false; }
  }
  function remember(tweet,parentID) {
    const id = tweet.id_str || tweet.rest_id || parentID;
    const items = tweet.extended_entities?.media ?? tweet.mediaDetails ?? tweet.entities?.media ??
      (tweet.media_entities && Object.values(tweet.media_entities)) ?? (tweet.video_info || tweet.videoInfo ? [tweet] : null);
    if (!Array.isArray(items)) return;
    const clips = [];
    for (const item of items) {
      if (!item || !['video','animated_gif','animatedGif'].includes(item.type)) continue;
      const variants = item.video_info?.variants ?? item.videoInfo?.variants ?? [];
      if (!Array.isArray(variants)) continue;
      if (item.ext_media_availability?.status && item.ext_media_availability.status !== 'Available') continue;
      const urls = variants.filter(v=>typeof v?.url === 'string' && /^https:\/\/(?:video|pbs)\.twimg\.com\//i.test(v.url)
        && !/\/(?:init|seg(?:ment)?)[_-]?\d*\.|\/(?:pl|aud)\/.*\.mp4(?:\?|$)/i.test(v.url))
        .sort((a,b)=>(b.bitrate || 0)-(a.bitrate || 0)).map(v=>v.url);
      if (item.media_url_https?.split('?')[0].endsWith('.gif')) urls.unshift(item.media_url_https);
      if (!urls.length) continue;
      const clip = {gif:item.type !== 'video', urls:[...new Set(urls)].slice(0,24)};
      clips.push(clip);
      for (const key of [item.id_str, (item.media_key || item.mediaKey)?.split('_').pop(), assetKey(item.media_url_https || item.mediaUrlHttps), ...urls.map(assetKey)]) {
        index(byAsset,key,clip,640);
      }
    }
    if (!clips.length) return;
    if (!tweet.video_info && !tweet.videoInfo && /^\d+$/.test(id || '')) index(media,String(id),clips,240);
  }
  // Only follow presentation wrappers. Never inspect quoted tweets, user
  // verification, arbitrary text or generic placement tracking as ad signals.
  function commercial(node, depth=0) {
    if (!node || typeof node !== 'object' || depth > 7) return false;
    const id = node.entryId || node.entry_id || '';
    const kind = node.__typename || node.itemType || node.entryType;
    if (options.hidePromoted && (
      /^(?:promoted(?:tweet|trend|user|video|account)?|sponsored|ad-slot|ad-tweet)(?:[-_:]|$)/i.test(id)
      || /^(?:Timeline)?(?:PromotedTweet|PromotedTrend|PromotedUser|PromotedVideo|AdSlot|VideoAd|SponsoredRecommendation)$/.test(kind)
      || node.promotedMetadata || node.promoted_metadata || node.adMetadata || node.ad_metadata
      || node.isPromoted === true || node.is_promoted === true)) return true;
    if (options.hidePremium && (/^(?:premium-upsell|premium-signup|subscribe-prompt)(?:-|$)/i.test(id)
      || /^(?:Timeline)?(?:PremiumUpsell|SubscriptionUpsell|PremiumSignup)$/.test(kind))) return true;
    return ['content','item','itemContent','item_content','tweet','tweet_results','result','legacy','clientEventInfo']
      .some(k=>commercial(node[k],depth+1));
  }
  const separator = x => /^separator(?:-|$)/i.test(x?.entryId) || x?.content?.entryType === 'TimelineSeparator';
  function prune(list) {
    const kept = [];
    let removed = false;
    for (const entry of list) {
      const children = entry?.content?.items;
      const size = Array.isArray(children) ? children.length : 0;
      if (size) prune(children);
      if (commercial(entry) || (size && !children.length)) {
        stats.removed++;
        removed = true;
      } else if (removed && separator(entry) && (!kept.length || separator(kept.at(-1)))) {
        continue;
      } else {
        kept.push(entry);
        removed = false;
      }
    }
    if (removed && separator(kept.at(-1))) kept.pop();
    if (kept.length !== list.length) list.splice(0,list.length,...kept);
  }
  function visit(node,depth=0,parentID) {
    if (!node || typeof node !== 'object' || depth > 55) return;
    if (Array.isArray(node)) { for (const x of node) visit(x,depth+1); return; }
    if (node.__typename==='User' && node.legacy) rememberCounts(node);
    if (node.extended_entities || node.entities?.media || node.mediaDetails || node.media_entities || node.video_info || node.videoInfo) remember(node,parentID);
    for (const key of Object.keys(node)) {
      const value = node[key];
      if (!value || typeof value !== 'object') continue;
      if (Array.isArray(value)) {
        if (['entries','moduleItems','module_items'].includes(key)) prune(value);
        if (options.hidePromoted && /^(?:video_ads|videoAds|ad_breaks|adBreaks|preRollAds|midRollAds|postRollAds|preroll_ads|midroll_ads|postroll_ads)$/.test(key)) {
          stats.breaks += value.length;
          value.length = 0;
        }
        if (key === 'instructions') {
          for (let i=value.length-1;i>=0;i--) {
            const instruction = value[i];
            if (commercial(instruction?.entry) || commercial(instruction?.replaceEntry?.entry)) {
              value.splice(i,1);
              stats.removed++;
            }
          }
        }
      }
      visit(value,depth+1,key === 'legacy' ? node.rest_id : undefined);
      if (key === 'retweeted_status_result') {
        const original = value.result?.tweet || value.result;
        const clips = media.get(original?.rest_id || original?.legacy?.id_str);
        if (clips && (node.id_str || parentID)) index(media,node.id_str || parentID,clips,240);
      }
    }
  }
  const latest = url => options.preferFollowing && /^\/home\/?$/.test(location.pathname)
    && /\/HomeLatestTimeline\/?$/i.test(new URL(url).pathname)
    && !document.documentElement?.matches('[data-classic-feed="manual"],[data-classic-feed="popular"]');
  function event(entry) {
    const item = entry?.content?.itemContent;
    const result = item?.tweet_results?.result;
    const tweet = result?.tweet || result;
    const id = tweet?.rest_id || tweet?.legacy?.id_str;
    const time = Date.parse(tweet?.legacy?.created_at);
    if (!/^tweet-\d+$/.test(entry?.entryId) || !/^\d{1,22}$/.test(id) || !Number.isFinite(time)) return;
    const original = tweet.legacy?.retweeted_status_result?.result;
    const source = original?.tweet?.rest_id || original?.rest_id || tweet.legacy?.retweeted_status_id_str;
    const by = tweet.core?.user_results?.result;
    return {entry,id,time,source,by:by?.core?.screen_name || by?.legacy?.screen_name};
  }
  // Only collect display fields from unambiguous timeline entries. Never store the response object.
  function collect(v) {
    const item=v.entry.content?.itemContent;
    const result=item?.tweet_results?.result;
    const eventTweet=result?.tweet || result;
    const original=eventTweet?.legacy?.retweeted_status_result?.result;
    const target=original?.tweet || original || eventTweet;
    const user=target?.core?.user_results?.result;
    const handle=user?.core?.screen_name || user?.legacy?.screen_name;
    const name=user?.core?.name || user?.legacy?.name || '';
    const text=target?.note_tweet?.note_tweet_results?.result?.text ?? target?.legacy?.full_text;
    const status=target?.rest_id || target?.legacy?.id_str;
    if(!/^\w{1,15}$/.test(handle||'') || !/^\d{1,22}$/.test(status||'') || typeof text!=='string' ||
       typeof name!=='string' || eventTweet?.__typename==='TweetUnavailable' ||
       result?.__typename==='TweetWithVisibilityResults' || original?.__typename==='TweetWithVisibilityResults' ||
       target?.legacy?.possibly_sensitive || target?.legacy?.withheld_in_countries?.length ||
       eventTweet?.legacy?.retweeted_status_id_str && !original || commercial(v.entry) ||
       item?.isRecommendation || item?.is_recommendation) return;
    const author=(v.source && v.by ? '@'+v.by+' ↻ ' : '')+name+' @'+handle;
    if(windowIDs.length<250)windowIDs.push(v.id);
    index(received,v.id,{id:v.id,time:v.time,path:'/'+handle+'/status/'+status,
      text:text.slice(0,3000),author:author.slice(0,140)},250);
  }
  // Respect the site's cursor boundaries, conversation modules and slot ranks.
  // Never suppress a later response wholesale: React may be rebuilding a page.
  function order(list) {
    const seen = new Set(), output = [];
    let run = [];
    function flush() {
      const ranks = run.map(e=>e.entry.sortIndex);
      if (ranks.every(x=>typeof x === 'string') || ranks.every(x=>x == null)) {
        const sorted = [...run].sort((a,b)=>b.time-a.time || b.id.length-a.id.length || b.id.localeCompare(a.id));
        if (sorted.some((v,i)=>v !== run[i])) {
          stats.reordered++;
          run = sorted;
          if (ranks[0] != null) run.forEach((v,i)=>v.entry.sortIndex=ranks[i]);
        }
      }
      for (const v of run) {
        output.push(v.entry);
        index(chronological,v.id,true,600);
        collect(v);
        if (v.source && v.by) index(shares,v.source+'@'+v.by.toLowerCase(),{id:v.id,time:v.time},400);
      }
      run = [];
    }
    for (const entry of list) {
      const item = entry?.content?.itemContent;
      if (options.hideRecommendations && !entry?.content?.items &&
          (/^(?:who-to-follow|suggested-tweet|recommended-tweet)-/i.test(entry?.entryId) ||
           item?.isRecommendation === true || item?.is_recommendation === true)) {
        stats.suggestions++;
        continue;
      }
      const v = event(entry);
      if (!v) { flush(); output.push(entry); continue; }
      if (seen.has(v.id)) { stats.duplicates++; continue; }
      seen.add(v.id);
      run.push(v);
    }
    flush();
    list.splice(0,list.length,...output);
  }
  function process(data,url) {
    try {
      const viewer=data?.data?.viewer?.user_results?.result;
      if(viewer) rememberCounts(viewer,true);
      if(data?.data?.user?.result) rememberCounts(data.data.user.result);
      visit(data);
      if (latest(url)) {
        const home = data?.data?.home;
        const instructions = home?.home_timeline_urt?.instructions ?? home?.timeline?.instructions ?? data?.instructions ?? data?.data?.instructions;
        let changed=false;
        windowIDs=[];
        if (Array.isArray(instructions)) for (const instruction of instructions) {
          if (Array.isArray(instruction?.entries)) { order(instruction.entries); changed=true; }
          else if(instruction?.entry) { order([instruction.entry]); changed=true; }
        }
        if (changed && document.documentElement) {
          document.documentElement.dataset.classicLatest=String(++revision);
          document.dispatchEvent(new Event('classic-latest'));
        }
      }
    } catch { stats.failed++; }
    return data;
  }
  const changes = () => stats.removed + stats.breaks + stats.duplicates + stats.reordered + stats.suggestions;
  function processText(text,url) {
    if (typeof text !== 'string' || !/"(?:entries|instructions|moduleItems|followers_count|extended_entities|mediaDetails|video_info|videoInfo|media_entities|video_ads|videoAds|ad_breaks|adBreaks|\w+RollAds|\w+roll_ads)"/.test(text)) return text;
    try {
      const n = changes();
      const data = process(JSON.parse(text),url);
      return n === changes() ? text : JSON.stringify(data);
    } catch { return text; }
  }
  function signal(url,status,retry) {
    if (!/^\/home\/?$/.test(location.pathname) || !/\/Home(?:Latest)?Timeline\/?$/i.test(new URL(url).pathname)) return;
    const root = document.documentElement;
    if (!root || status == null) return;
    if (status === 429 || status === 0 || status >= 500) {
      const wait = Number(retry)*1000 || Date.parse(retry)-Date.now() || 0;
      const count = Math.min(6,Number(root.dataset.classicFailures || 0)+1);
      root.dataset.classicFailures = String(count);
      root.dataset.classicStatus = String(status);
      root.dataset.classicRetry = String(Math.max(Number(root.dataset.classicRetry || 0),
        Date.now()+Math.max(wait,(status === 429 ? 60000 : 15000)*2**(count-1))));
    } else if (status >= 200 && status < 300) {
      delete root.dataset.classicFailures;
      delete root.dataset.classicStatus;
    }
  }
  if (window.Response) {
    for (const key of ['json','text']) {
      const original = Response.prototype[key];
      Response.prototype[key] = function(...args) {
        const result = original.apply(this,args);
        if (!eligible(this.url)) return result;
        signal(this.url,this.status,this.headers?.get('Retry-After'));
        return result.then(value=>(key === 'json' ? process : processText)(value,this.url));
      };
    }
  }
  const cache = new WeakMap();
  for (const key of ['response','responseText']) {
    const proto = XMLHttpRequest.prototype;
    const desc = Object.getOwnPropertyDescriptor(proto,key);
    if (!desc?.get || !desc.configurable) continue;
    Object.defineProperty(proto,key,{...desc,get() {
      const raw = desc.get.call(this);
      if (this.readyState !== 4 || !['','text','json'].includes(this.responseType) || !eligible(this.responseURL)) return raw;
      const prior = cache.get(this);
      if (prior && prior.raw === raw) return prior.result;
      signal(this.responseURL,this.status,this.getResponseHeader?.('Retry-After'));
      const result = typeof raw === 'string' ? processText(raw,this.responseURL) : process(raw,this.responseURL);
      cache.set(this,{raw,result});
      return result;
    }});
  }
})();
"""#
}
